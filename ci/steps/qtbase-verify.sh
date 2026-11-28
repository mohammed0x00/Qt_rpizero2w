#!/usr/bin/env bash
# Check that every TLS and graphics feature the SDK relies on is enabled.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

cache="$ROOT/qt-build/qtbase/CMakeCache.txt"
failed=0
summary "" "| qtbase feature | Expected | Actual |" "|---|---|---|"
check() {
    local feature="$1" expected="$2" severity="$3" actual
    actual="$(cache_value "$cache" "QT_FEATURE_$feature")"
    if [[ "$actual" == "$expected" ]]; then
        summary "| $feature | $expected | ✅ $actual |"
    elif [[ "$severity" == warn ]]; then
        summary "| $feature | $expected | ⚠️ ${actual:-unset} |"
        warn "Qt feature $feature is ${actual:-unset}; touch input falls back to evdev"
    else
        summary "| $feature | $expected | ❌ ${actual:-unset} |"
        printf '::error::Qt feature %s is %s (expected %s)\n' "$feature" "${actual:-unset}" "$expected"
        failed=1
    fi
}
for feature in ssl openssl openssl_runtime; do check "$feature" ON error; done
for feature in opengl opengles2 egl eglfs kms gbm eglfs_gbm linuxfb evdev; do check "$feature" ON error; done
module_selected qtwayland && check wayland ON error
check mtdev OFF error
for feature in libinput libudev xkbcommon; do check "$feature" ON warn; done
((failed == 0)) || die "qtbase configuration is missing required features; see qt-build/qtbase/config.summary"
