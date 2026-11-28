#!/usr/bin/env bash
# Install the Qt x86_64 host tools (same version as the target) with aqt.
# Cross-building the add-on modules runs their code generators from it.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

venv="$ROOT/host-tools/aqt-venv"
host_root="$ROOT/host-tools/Qt"
host_arch=linux_gcc_64

if [[ ! -x "$venv/bin/aqt" ]]; then
    say "Installing aqtinstall"
    python3 -m venv "$venv"
    "$venv/bin/python" -m pip install --quiet --upgrade pip aqtinstall
fi
"$venv/bin/aqt" version

say "Installing Qt $QT_VERSION $host_arch host tools"
"$venv/bin/aqt" list-qt linux desktop --arch "$QT_VERSION" \
    | tr ' ' '\n' | grep -x "$host_arch" >/dev/null \
    || die "Qt $QT_VERSION $host_arch is unavailable"
for attempt in 1 2 3; do
    "$venv/bin/aqt" install-qt linux desktop "$QT_VERSION" "$host_arch" \
        -m "${HOST_QT_AQT_MODULES[@]}" -O "$host_root" && break
    ((attempt < 3)) || die "aqt install-qt failed"
    warn "aqt install-qt failed (attempt $attempt); retrying"
    sleep 30
done
[[ -x "$HOST_QT/bin/qt-cmake" ]] || die "Host Qt installation is incomplete"
[[ "$("$HOST_QT/bin/qmake" -query QT_VERSION)" == "$QT_VERSION" ]] \
    || die "Host Qt must match the target Qt version ($QT_VERSION)"
rm -rf -- "$venv"   # not needed by the SDK
summary "- Host Qt $QT_VERSION (\`gcc_64\`, ${#HOST_QT_AQT_MODULES[@]} add-on modules): $(human_size "$HOST_QT")"
