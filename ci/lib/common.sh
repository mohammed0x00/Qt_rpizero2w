# shellcheck shell=bash
# Shared helpers for the workflow stage scripts in ci/steps/.
# Every step script sources this file first.

set -Eeuo pipefail

CI_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck disable=SC2034 # used by the step scripts
REPO_DIR="$(cd -- "$CI_DIR/.." && pwd -P)"
# shellcheck source=../config.sh
source "$CI_DIR/config.sh"

# The SDK root is identical in every job, because CMake and the Qt helper
# scripts record absolute paths. setup-runner bind-mounts it on the disk with
# the most free space.
ROOT="${SDK_ROOT:?SDK_ROOT must be set by the workflow}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 2)}"
SKIP_MODULES="${SKIP_MODULES:-}"
ARTIFACT_DIR="${ARTIFACT_DIR:-${RUNNER_TEMP:-/tmp}/sdk-artifacts}"
# shellcheck disable=SC2034
TOOLCHAIN_ROOT="$ROOT/toolchains/$GNU_TOOLCHAIN_DIR"
HOST_QT="$ROOT/host-tools/Qt/$QT_VERSION/gcc_64"

die() {
    printf '::error::%s\n' "$*" >&2
    exit 1
}
warn() { printf '::warning::%s\n' "$*" >&2; }
say() { printf '\n==> %s\n' "$*"; }
need() { command -v "$1" >/dev/null 2>&1 || die "Missing command: $1"; }

# Markdown for the run's summary page (no-op outside GitHub Actions).
summary() { printf '%s\n' "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
output() { printf '%s=%s\n' "$1" "$2" >> "${GITHUB_OUTPUT:-/dev/null}"; }

trap 'printf "::error file=%s,line=%s::Step failed (exit status %s)\n" "${BASH_SOURCE[0]}" "$LINENO" "$?" >&2' ERR

human_size() { du -sh --apparent-size "$@" 2>/dev/null | awk '{print $1}'; }
free_gib() { df -Pk "$1" | awk 'NR == 2 {printf "%.1f", $4 / 1048576}'; }

download_file() {
    local url="$1" destination="$2"
    [[ -f "$destination" ]] && return
    curl -fL --retry 5 --retry-delay 5 --retry-all-errors --continue-at - \
        --no-progress-meter -o "${destination}.part" "$url"
    mv -- "${destination}.part" "$destination"
}

cache_value() {
    local cache="$1" key="$2"
    [[ -f "$cache" ]] || return 0
    awk -v prefix="$key:" '
        !seen && index($0, prefix) == 1 {
            value=$0; sub(/^[^=]*=/, "", value); print value; seen=1
        }
    ' "$cache"
}

verify_aarch64_elf() {
    local binary="$1" description header
    description="$(file -L "$binary")"
    header="$(readelf -h -W "$binary")"
    printf '%s\n' "$description"
    grep -q 'ELF 64-bit' <<<"$description" || die "$binary is not ELF64"
    grep -q 'Machine:.*AArch64' <<<"$header" \
        || die "$binary has the wrong ELF machine type"
}

version_is_newer() {
    local actual="$1" maximum="$2"
    [[ "$actual" != "$maximum" && \
       "$(printf '%s\n%s\n' "$actual" "$maximum" | sort -V | tail -n 1)" == "$actual" ]]
}

maximum_required_symbol() {
    local binary="$1" pattern="$2"
    readelf --version-info -W "$binary" 2>/dev/null \
        | grep -oE "$pattern" | sort -Vu | tail -n 1 || true
}

# Raspberry Pi OS Bookworm: glibc 2.36, GCC 12 libstdc++.
verify_bookworm_abi() {
    local binary="$1" glibc glibcxx cxxabi
    glibc="$(maximum_required_symbol "$binary" 'GLIBC_[0-9]+(\.[0-9]+)+')"
    glibcxx="$(maximum_required_symbol "$binary" 'GLIBCXX_[0-9]+(\.[0-9]+)+')"
    cxxabi="$(maximum_required_symbol "$binary" 'CXXABI_[0-9]+(\.[0-9]+)+')"
    if [[ -n "$glibc" ]] && version_is_newer "$glibc" "GLIBC_2.36"; then
        die "$binary requires $glibc; Raspberry Pi OS Bookworm provides at most GLIBC_2.36"
    fi
    if [[ -n "$glibcxx" ]] && version_is_newer "$glibcxx" "GLIBCXX_3.4.30"; then
        die "$binary requires $glibcxx; Bookworm GCC 12 provides at most GLIBCXX_3.4.30"
    fi
    if [[ -n "$cxxabi" ]] && version_is_newer "$cxxabi" "CXXABI_1.3.13"; then
        die "$binary requires $cxxabi; Bookworm GCC 12 provides at most CXXABI_1.3.13"
    fi
    printf 'ABI requirements: %s%s%s\n' "${glibc:-no GLIBC requirement}" \
        "${glibcxx:+, $glibcxx}" "${cxxabi:+, $cxxabi}"
}

# ---------------------------------------------------------------- modules

SELECTED_MODULES=()
select_modules() {
    local module skip known
    local -a skipped=()
    IFS=',' read -r -a skipped <<<"$SKIP_MODULES"
    for skip in "${skipped[@]}"; do
        skip="${skip// /}"
        [[ -n "$skip" ]] || continue
        known=0
        for module in "${QT_ADDON_MODULES[@]}"; do
            [[ "$module" == "$skip" ]] && known=1
        done
        ((known)) || die "skip_modules: unknown module '$skip'"
        case "$skip" in
            qtshadertools|qtdeclarative)
                die "$skip is required by Qt Quick and the application; it cannot be skipped" ;;
        esac
    done
    SELECTED_MODULES=()
    for module in "${QT_ADDON_MODULES[@]}"; do
        [[ ",${SKIP_MODULES// /}," == *",$module,"* ]] || SELECTED_MODULES+=( "$module" )
    done
}
select_modules

module_selected() {
    local wanted="$1" module
    for module in "${SELECTED_MODULES[@]}"; do
        [[ "$module" == "$wanted" ]] && return 0
    done
    return 1
}

# Same inputs as the original script's fingerprint, so every stage can check
# it is building against the identical sysroot/toolchain/OpenSSL.
configuration_fingerprint() {
    {
        printf '%s\n' "recipe=$BUILD_RECIPE" "root=$ROOT" "host=$HOST_QT" "qt=$QT_VERSION"
        sha256sum "$ROOT/toolchain-zero2w-aarch64.cmake" \
            "$ROOT/sysroot/.graphics-dev-complete" \
            "$ROOT/dependencies/openssl/.complete" \
            "$ROOT/dependencies/openssl/include/openssl/opensslv.h" \
            "$ROOT/dependencies/openssl/lib/libssl.so.3" \
            "$ROOT/dependencies/openssl/lib/libcrypto.so.3"
    } | sha256sum | awk '{print $1}'
}

# ------------------------------------------------------- isolated arm64 APT

# Fills the global APT_OPTIONS array for an APT root that never touches the
# host's package state or architecture configuration.
APT_OPTIONS=()
isolated_apt() {
    local apt_root="$1" sources="$2"
    mkdir -p "$apt_root/state/lists/partial" "$apt_root/cache/archives/partial" "$apt_root/log"
    touch "$apt_root/status"
    printf '%s\n' "$sources" > "$apt_root/sources.list"
    APT_OPTIONS=(
        -o "Dir::Etc::main=-"
        -o "Dir::Etc::parts=-"
        -o "Dir::Etc::sourcelist=$apt_root/sources.list"
        -o "Dir::Etc::sourceparts=-"
        -o "Dir::State=$apt_root/state"
        -o "Dir::State::status=$apt_root/status"
        -o "Dir::State::lists=$apt_root/state/lists"
        -o "Dir::Cache=$apt_root/cache"
        -o "Dir::Log=$apt_root/log"
        -o "APT::Architecture=arm64"
        -o "APT::Architectures::=arm64"
        -o "APT::Sandbox::User=$(id -un)"
        -o "Acquire::Languages=none"
        -o "APT::Update::Error-Mode=any"
        -o "Acquire::Retries=5"
    )
    apt-get "${APT_OPTIONS[@]}" update
}

sysroot_package_version() {
    local package="$1"
    awk -v want="$package" '
        BEGIN { RS = ""; FS = "\n" }
        {
            name = ""; version = ""; installed = 0
            for (i = 1; i <= NF; i++) {
                if ($i == "Package: " want) name = want
                else if ($i ~ /^Version: /) version = substr($i, 10)
                else if ($i ~ /^Status: .* installed$/) installed = 1
            }
            if (name != "" && installed) { print version; exit }
        }
    ' "$ROOT/sysroot/var/lib/dpkg/status"
}

# --------------------------------------------------------------- monitoring

# Prints disk, memory and load every $1 seconds (default 300) while a long
# build runs, so progress and resource pressure are visible in the log.
start_resource_monitor() {
    local interval="${1:-300}"
    (
        trap - ERR
        set +e
        while sleep "$interval"; do
            printf '[monitor %(%H:%M:%S)T] free disk %s GiB | mem used %s | load %s\n' -1 \
                "$(free_gib "$ROOT")" \
                "$(free -h | awk '/^Mem:/ {print $3 "/" $2}')" \
                "$(cut -d' ' -f1-3 /proc/loadavg)"
        done
    ) &
    MONITOR_PID=$!
    trap 'kill "$MONITOR_PID" 2>/dev/null || true' EXIT
}
