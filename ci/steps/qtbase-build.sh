#!/usr/bin/env bash
# Compile qtbase.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

build_dir="$ROOT/qt-build/qtbase"
start_resource_monitor 300
start=$SECONDS
cmake --build "$build_dir" --parallel "$JOBS" \
    || die "qtbase build failed; fix this first error before building other Qt modules"
[[ -e "$build_dir/lib/libQt6Core.so.$QT_VERSION" ]] \
    || die "qtbase reported success but did not produce libQt6Core.so.$QT_VERSION"
minutes=$(( (SECONDS - start) / 60 ))
summary "- qtbase compiled in **${minutes} min** with $JOBS jobs"
