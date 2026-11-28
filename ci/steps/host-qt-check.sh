#!/usr/bin/env bash
# Every selected module's host code generator must exist in the host Qt.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

missing=()
summary "" "| Module | Host tool | Found |" "|---|---|---|"
for entry in "${HOST_QT_TOOLS[@]}"; do
    module="${entry%%:*}" tool="${entry#*:}"
    module_selected "$module" || continue
    if [[ -x "$HOST_QT/$tool" ]]; then
        summary "| $module | \`$tool\` | ✅ |"
    else
        summary "| $module | \`$tool\` | ❌ |"
        missing+=( "$module needs $HOST_QT/$tool" )
    fi
done
[[ -n "$(find "$HOST_QT" -type f -name qmlcachegen -print -quit)" ]] || missing+=( "qmlcachegen" )
# Every host tool must also start on this runner (no unresolved libraries).
for entry in "${HOST_QT_TOOLS[@]}"; do
    module="${entry%%:*}" tool="${entry#*:}"
    module_selected "$module" && [[ -x "$HOST_QT/$tool" ]] || continue
    unresolved="$(ldd "$HOST_QT/$tool" | awk '/not found/ {print $1}' | sort -u | paste -sd' ')"
    if [[ -n "$unresolved" ]]; then
        missing+=( "$tool cannot start; missing host libraries: $unresolved" )
    fi
done
"$HOST_QT/bin/qsb" --version >/dev/null 2>&1 || missing+=( "bin/qsb does not run on this host" )
# qtgrpc's host generators are protoc plugins; Qt finds protoc as WrapProtoc.
if module_selected qtgrpc && ! command -v protoc >/dev/null 2>&1; then
    missing+=( "qtgrpc needs the host Protobuf compiler (protoc)" )
fi
if ((${#missing[@]})); then
    printf '  %s\n' "${missing[@]}" >&2
    die "The host Qt lacks tools for the selected modules (or skip those modules)"
fi
