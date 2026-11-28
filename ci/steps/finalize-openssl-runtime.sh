#!/usr/bin/env bash
# The TLS backend dlopens libssl/libcrypto; install explicit copies beside the
# Qt libraries, with their licences.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

prefix="$ROOT/dependencies/openssl"
[[ -f "$ROOT/qt-target/plugins/tls/libqopensslbackend.so" ]] \
    || die "The OpenSSL TLS plugin was not built/installed; do not deploy this Qt runtime"
cp -p "$prefix/lib/libssl.so.3" "$prefix/lib/libcrypto.so.3" "$ROOT/qt-target/lib/"
mkdir -p "$ROOT/qt-target/licenses/OpenSSL"
cp -a "$prefix/licenses/." "$ROOT/qt-target/licenses/OpenSSL/"
summary "- OpenSSL runtime ($(cat "$prefix/.complete")) installed into qt-target/lib"
