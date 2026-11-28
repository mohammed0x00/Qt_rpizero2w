#!/usr/bin/env bash
# Configure, build and install Qt add-on modules in the given order against
# ROOT/qt-target. Each module's objects are removed once it is installed;
# only its markers and config.summary are kept.
# Usage: modules-build.sh MODULE...
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

fingerprint="$(configuration_fingerprint)"
[[ "$(cat "$ROOT/qt-build/qtbase/.sdk-installed")" == "$fingerprint" ]] \
    || die "qt-target was built with a different sysroot/toolchain/OpenSSL configuration"

start_resource_monitor 300
summary "| Module | Result | Time | Free disk after |" "|---|---|---|---|"
for module in "$@"; do
    if ! module_selected "$module"; then
        summary "| $module | ⏭️ skipped on request | | |"
        continue
    fi
    source_dir="$ROOT/qt-source/${module}-everywhere-src-$QT_VERSION"
    build_dir="$ROOT/qt-build/$module"
    if [[ -f "$build_dir/.sdk-installed" && "$(cat "$build_dir/.sdk-installed")" == "$fingerprint" ]]; then
        summary "| $module | ✅ already installed | | |"
        continue
    fi
    free_kib="$(df -Pk "$ROOT" | awk 'NR == 2 {print $4}')"
    ((free_kib >= MIN_FREE_GIB * 1024 * 1024)) \
        || die "Only $((free_kib / 1048576)) GiB free before $module (need $MIN_FREE_GIB GiB)"

    echo "::group::$module"
    start=$SECONDS
    rm -rf -- "$build_dir"
    mkdir -p "$build_dir"
    module_options=()
    [[ "$module" != qtdeclarative ]] || module_options+=( -DFEATURE_qml_network=ON )
    status=ok
    # qt-configure-module forwards raw CMake -D options only after "--".
    (cd "$build_dir" && bash "$ROOT/qt-target/bin/qt-configure-module" "$source_dir" -- "${module_options[@]}") \
        || status="configure failed"
    if [[ "$status" == ok ]]; then
        cmake --build "$build_dir" --parallel "$JOBS" || status="build failed"
    fi
    if [[ "$status" == ok ]]; then
        cmake --install "$build_dir" || status="install failed"
    fi
    echo "::endgroup::"
    elapsed="$(( (SECONDS - start) / 60 )) min"
    if [[ "$status" != ok ]]; then
        summary "| $module | ❌ $status | $elapsed | $(free_gib "$ROOT") GiB |"
        die "$module $status. Re-run the failed job, or leave it out with skip_modules=$module"
    fi
    printf '%s\n' "$fingerprint" > "$build_dir/.sdk-configured"
    printf '%s\n' "$fingerprint" > "$build_dir/.sdk-installed"
    # Prune everything except the markers and the configuration summary.
    find "$build_dir" -mindepth 1 -maxdepth 1 \
        ! -name .sdk-configured ! -name .sdk-installed ! -name config.summary \
        -exec rm -rf -- {} +
    rm -rf -- "$source_dir"
    summary "| $module | ✅ installed | $elapsed | $(free_gib "$ROOT") GiB |"
    printf '==> %s installed in %s; qt-target is now %s\n' "$module" "$elapsed" "$(human_size "$ROOT/qt-target")"
done
summary "" "qt-target size after this stage: **$(human_size "$ROOT/qt-target")**"
