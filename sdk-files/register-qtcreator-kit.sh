#!/usr/bin/env bash
# Registers this SDK in Qt Creator as the kit "Raspberry Pi Zero 2 W AArch64
# Qt 6.8.3": the Arm GNU GCC 12 C/C++ compilers, the target Qt (qmake), a
# debugger, the sysroot, Ninja and the CMake toolchain settings. Optionally
# also adds the Pi as a Generic Linux device so Qt Creator can deploy, run and
# debug on it.
#
# Close Qt Creator first: it overwrites its settings when it exits.
#
# Usage: bash register-qtcreator-kit.sh [--device HOST] [--user USER] [--port N]
#                                       [--sdktool PATH] [--settings DIR] [--remove]
set -Eeuo pipefail

sdk_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
toolchain_bin="$sdk_root/toolchains/arm-gnu-toolchain-12.2.rel1-x86_64-aarch64-none-linux-gnu/bin"
settings="$HOME/.config/QtProject/qtcreator"
sdktool="${SDKTOOL:-}"
device_host="" device_user="pi" device_port=22 remove_only=0

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
while (($#)); do
    case "$1" in
        --device) device_host="${2:?--device needs a host or IP}"; shift 2 ;;
        --user) device_user="${2:?--user needs a name}"; shift 2 ;;
        --port) device_port="${2:?--port needs a number}"; shift 2 ;;
        --sdktool) sdktool="${2:?--sdktool needs a path}"; shift 2 ;;
        --settings) settings="${2:?--settings needs a directory}"; shift 2 ;;
        --remove) remove_only=1; shift ;;
        -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: $1" ;;
    esac
done

# Qt Creator's sdktool ships in <QtCreator>/libexec/qtcreator/sdktool.
if [[ -z "$sdktool" ]]; then
    for candidate in \
        "$HOME/Qt/Tools/QtCreator/libexec/qtcreator/sdktool" \
        /opt/Qt/Tools/QtCreator/libexec/qtcreator/sdktool \
        /opt/qtcreator/libexec/qtcreator/sdktool \
        /usr/libexec/qtcreator/sdktool \
        /usr/lib/x86_64-linux-gnu/qtcreator/libexec/sdktool; do
        [[ -x "$candidate" ]] && { sdktool="$candidate"; break; }
    done
    if [[ -z "$sdktool" ]] && qtc="$(command -v qtcreator 2>/dev/null)"; then
        candidate="$(dirname "$(realpath "$qtc")")/../libexec/qtcreator/sdktool"
        [[ -x "$candidate" ]] && sdktool="$candidate"
    fi
fi
[[ -x "$sdktool" ]] || die "Qt Creator's sdktool was not found; pass --sdktool <QtCreator>/libexec/qtcreator/sdktool"
if pgrep -x qtcreator >/dev/null 2>&1; then
    die "Qt Creator is running. Close it first, or it will overwrite the new kit when it exits."
fi
[[ -f "$sdk_root/.sdk-build-root" && "$(cat "$sdk_root/.sdk-build-root")" != "$sdk_root" ]] \
    && die "This SDK was moved. Run: bash $sdk_root/relocate-sdk.sh"
for required in "$toolchain_bin/aarch64-none-linux-gnu-gcc" "$sdk_root/qt-target/bin/qmake" \
                "$sdk_root/toolchain-zero2w-aarch64.cmake" "$sdk_root/sysroot/etc/os-release"; do
    [[ -e "$required" ]] || die "SDK file missing: $required"
done
mkdir -p "$settings"

abi=arm-linux-generic-elf-64bit
id=rpizero2w-aarch64-qt683
tc_c="ProjectExplorer.ToolChain.Gcc:$id.gcc"
tc_cxx="ProjectExplorer.ToolChain.Gcc:$id.g++"
tool() { "$sdktool" --sdkpath="$settings" "$@"; }

# Remove an earlier registration so the script can be run again (a missing
# entry makes rm* fail, which is fine here).
tool rmKit --id "$id.kit" 2>/dev/null || true
tool rmQt --id "$id.qt" 2>/dev/null || true
tool rmTC --id "$tc_c" 2>/dev/null || true
tool rmTC --id "$tc_cxx" 2>/dev/null || true
tool rmDebugger --id "$id.gdb" 2>/dev/null || true
tool rmDev --id "$id.device" 2>/dev/null || true
if ((remove_only)); then
    printf 'Removed the Raspberry Pi Zero 2 W kit from %s\n' "$settings"
    exit 0
fi

tool addTC --id "$tc_c" --language C --name "Raspberry Pi Zero 2 W GCC 12 (C)" \
    --path "$toolchain_bin/aarch64-none-linux-gnu-gcc" --abi "$abi" --supportedAbis "$abi"
tool addTC --id "$tc_cxx" --language Cxx --name "Raspberry Pi Zero 2 W GCC 12 (C++)" \
    --path "$toolchain_bin/aarch64-none-linux-gnu-g++" --abi "$abi" --supportedAbis "$abi"
tool addQt --id "$id.qt" --name "Qt 6.8.3 Raspberry Pi Zero 2 W (aarch64)" \
    --qmake "$sdk_root/qt-target/bin/qmake" --type RemoteLinux.EmbeddedLinuxQt --abis "$abi"

# gdb-multiarch (Ubuntu package) is preferred; the toolchain's own gdb is the
# fallback when it runs on this host.
debugger=""
if command -v gdb-multiarch >/dev/null 2>&1; then
    debugger="$(command -v gdb-multiarch)"
elif "$toolchain_bin/aarch64-none-linux-gnu-gdb" --version >/dev/null 2>&1; then
    debugger="$toolchain_bin/aarch64-none-linux-gnu-gdb"
fi
debugger_args=()
if [[ -n "$debugger" ]]; then
    tool addDebugger --id "$id.gdb" --name "GDB for Raspberry Pi Zero 2 W" --engine 1 \
        --binary "$debugger" --abis "$abi"
    debugger_args=( --debuggerid "$id.gdb" )
else
    printf 'WARNING: no aarch64 debugger found; install one with: sudo apt install gdb-multiarch\n' >&2
fi

device_args=()
if [[ -n "$device_host" ]]; then
    # Type 0 = hardware device, authentication 0 = default SSH keys/agent.
    tool addDev --id "$id.device" --name "Raspberry Pi Zero 2 W ($device_host)" --type 0 \
        --osType GenericLinuxOsType --origin 0 --host "$device_host" --sshPort "$device_port" \
        --uname "$device_user" --authentication 0 --timeout 10 --freePorts 10000-10100
    device_args=( --device "$id.device" )
fi

tool addKit --id "$id.kit" --name "Raspberry Pi Zero 2 W AArch64 Qt 6.8.3" \
    --devicetype GenericLinuxOsType "${device_args[@]}" "${debugger_args[@]}" \
    --sysroot "$sdk_root/sysroot" \
    --Ctoolchain "$tc_c" --Cxxtoolchain "$tc_cxx" \
    --qt "$id.qt" \
    --cmake-generator "Ninja:::" \
    --cmake-config "CMAKE_TOOLCHAIN_FILE:FILEPATH=$sdk_root/toolchain-zero2w-aarch64.cmake" \
    --cmake-config "CMAKE_PREFIX_PATH:PATH=$sdk_root/qt-target" \
    --cmake-config "Qt6_DIR:PATH=$sdk_root/qt-target/lib/cmake/Qt6" \
    --cmake-config "QT_HOST_PATH:PATH=$sdk_root/host-tools/Qt/6.8.3/gcc_64" \
    --cmake-config "QT_QMAKE_EXECUTABLE:FILEPATH=$sdk_root/qt-target/bin/qmake"

printf 'Registered kit "Raspberry Pi Zero 2 W AArch64 Qt 6.8.3" in %s\n' "$settings"
printf '  Compilers: %s/aarch64-none-linux-gnu-{gcc,g++}\n' "$toolchain_bin"
printf '  Qt:        %s/qt-target/bin/qmake\n' "$sdk_root"
printf '  Sysroot:   %s/sysroot\n' "$sdk_root"
printf '  Debugger:  %s\n' "${debugger:-none}"
if [[ -n "$device_host" ]]; then
    printf '  Device:    %s@%s:%s (Generic Linux; add your SSH key with ssh-copy-id)\n' \
        "$device_user" "$device_host" "$device_port"
    printf 'For debugging, install gdbserver on the Pi: sudo apt install gdbserver\n'
else
    printf 'No device added. Re-run with --device <pi-ip> [--user <name>] to deploy/run from Qt Creator.\n'
fi
