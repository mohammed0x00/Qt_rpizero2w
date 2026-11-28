#!/usr/bin/env bash
# Stage 0: validate the inputs and show which modules each stage builds.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

say "Qt $QT_VERSION for Raspberry Pi Zero 2 W (Cortex-A53, Bookworm arm64), recipe $BUILD_RECIPE"
printf 'SDK root:      %s\n' "$ROOT"
printf 'Image:         %s\n' "$IMAGE_URL"
printf 'Toolchain:     Arm GNU %s\n' "$GNU_TOOLCHAIN_VERSION"
printf 'Skip modules:  %s\n' "${SKIP_MODULES:-none}"
printf 'Selected (%s): %s\n' "${#SELECTED_MODULES[@]}" "${SELECTED_MODULES[*]}"

summary "## Build plan" "" \
    "| Setting | Value |" "|---|---|" \
    "| Qt | $QT_VERSION (recipe $BUILD_RECIPE: EGLFS KMS/GBM + LinuxFB, OpenSSL runtime, no mtdev) |" \
    "| Target | Raspberry Pi Zero 2 W, Cortex-A53, Raspberry Pi OS Bookworm arm64 |" \
    "| Image | \`$(basename "$IMAGE_URL")\` |" \
    "| Cross compiler | Arm GNU Toolchain $GNU_TOOLCHAIN_VERSION (GCC 12) |" \
    "| SDK root | \`$ROOT\` |" \
    "| Skipped modules | ${SKIP_MODULES:-none} |" "" \
    "| Stage | Modules |" "|---|---|"
for stage_var in STAGE_MODULES_QUICK STAGE_MODULES_NETWORK STAGE_MODULES_TOOLS_3D STAGE_MODULES_MEDIA STAGE_MODULES_EXTRAS; do
    stage="${stage_var#STAGE_MODULES_}"
    list=""
    for module in ${!stage_var}; do
        if module_selected "$module"; then list+="$module "; else list+="~~$module~~ "; fi
    done
    summary "| ${stage,,} | $list|"
done

# Every selected module must belong to exactly one stage.
for module in "${SELECTED_MODULES[@]}"; do
    count=0
    for stage_var in $(compgen -A variable | grep '^STAGE_MODULES_'); do
        [[ " ${!stage_var} " == *" $module "* ]] && count=$((count + 1))
    done
    ((count == 1)) || die "$module is assigned to $count stages in the workflow (expected 1)"
done
