#!/usr/bin/env bash
# Add the deployment helper, instructions and relocation script to the SDK.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

install -m 0755 "$REPO_DIR/sdk-files/deploy-qt-runtime.sh" "$ROOT/deploy-qt-runtime.sh"
install -m 0755 "$REPO_DIR/sdk-files/relocate-sdk.sh" "$ROOT/relocate-sdk.sh"
install -m 0755 "$REPO_DIR/sdk-files/register-qtcreator-kit.sh" "$ROOT/register-qtcreator-kit.sh"
install -m 0644 "$REPO_DIR/sdk-files/DEPLOYMENT.txt" "$ROOT/DEPLOYMENT.txt"
printf '%s\n' "$ROOT" > "$ROOT/.sdk-build-root"
summary "- deploy-qt-runtime.sh, relocate-sdk.sh, register-qtcreator-kit.sh and DEPLOYMENT.txt added"
