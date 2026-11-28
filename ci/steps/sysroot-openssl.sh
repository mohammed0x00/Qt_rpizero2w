#!/usr/bin/env bash
# Fetch matching Debian Bookworm arm64 libssl-dev/libssl3 into the isolated
# prefix ROOT/dependencies/openssl (Qt's OpenSSL runtime TLS backend).
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

prefix="$ROOT/dependencies/openssl"
keyring=/usr/share/keyrings/debian-archive-keyring.gpg
[[ -r "$keyring" ]] || die "Install debian-archive-keyring on the host"

say "Downloading matching Bookworm arm64 OpenSSL headers and shared libraries"
isolated_apt "$ROOT/dependencies/bookworm-apt" "\
deb [arch=arm64 signed-by=$keyring] https://deb.debian.org/debian bookworm main
deb [arch=arm64 signed-by=$keyring] https://deb.debian.org/debian bookworm-updates main
deb [arch=arm64 signed-by=$keyring] https://security.debian.org/debian-security bookworm-security main"

# Consume the whole output (an early awk exit can SIGPIPE apt-cache).
dev_version="$(LC_ALL=C apt-cache "${APT_OPTIONS[@]}" policy libssl-dev:arm64 \
    | awk '$1 == "Candidate:" && !seen {print $2; seen=1}')" \
    || die "Could not query the Bookworm arm64 OpenSSL version"
[[ -n "$dev_version" && "$dev_version" != '(none)' ]] || die "No Bookworm arm64 libssl-dev candidate"

stage="$(mktemp -d "$ROOT/dependencies/.openssl-XXXXXX")"
mkdir -p "$stage/packages" "$stage/root" "$stage/prefix/include/openssl" "$stage/prefix/lib"
(cd "$stage/packages" && apt-get "${APT_OPTIONS[@]}" download \
    "libssl-dev:arm64=$dev_version" "libssl3:arm64=$dev_version")
runtime_version=""
for package in "$stage/packages/"*.deb; do
    [[ -f "$package" ]] || die "OpenSSL package download did not produce .deb files"
    name="$(dpkg-deb -f "$package" Package)"
    [[ "$(dpkg-deb -f "$package" Architecture)" == arm64 &&
       "$(dpkg-deb -f "$package" Version)" == "$dev_version" ]] \
        || die "Unexpected architecture/version in $package"
    case "$name" in
        libssl-dev) ;;
        libssl3) runtime_version="$dev_version" ;;
        *) die "Unexpected OpenSSL dependency package: $name" ;;
    esac
    dpkg-deb -x "$package" "$stage/root"
done
[[ "$runtime_version" == "$dev_version" ]] || die "Matching libssl3 was not downloaded"
[[ -f "$stage/root/usr/include/openssl/ssl.h" &&
   -f "$stage/root/usr/include/aarch64-linux-gnu/openssl/opensslconf.h" ]] \
    || die "OpenSSL development headers were not extracted"
cp -a "$stage/root/usr/include/openssl/." "$stage/prefix/include/openssl/"
# The Arm 'none-linux-gnu' compiler does not search Debian's multiarch include
# directory, so put the architecture headers beside the common ones.
cp -a "$stage/root/usr/include/aarch64-linux-gnu/openssl/." "$stage/prefix/include/openssl/"
ssl_library="$(find "$stage/root" -type f -name libssl.so.3 -print -quit)"
crypto_library="$(find "$stage/root" -type f -name libcrypto.so.3 -print -quit)"
[[ -n "$ssl_library" && -n "$crypto_library" ]] || die "OpenSSL runtime libraries are missing"
cp "$ssl_library" "$stage/prefix/lib/libssl.so.3"
cp "$crypto_library" "$stage/prefix/lib/libcrypto.so.3"
for library in "$stage/prefix/lib/libssl.so.3" "$stage/prefix/lib/libcrypto.so.3"; do
    verify_aarch64_elf "$library"
    verify_bookworm_abi "$library"
done
ln -s libssl.so.3 "$stage/prefix/lib/libssl.so"
ln -s libcrypto.so.3 "$stage/prefix/lib/libcrypto.so"
cp -a "$stage/root/usr/share/doc" "$stage/prefix/licenses"
printf 'Debian Bookworm arm64 OpenSSL %s\n' "$dev_version" > "$stage/prefix/.complete"
rm -rf -- "$prefix"
mv "$stage/prefix" "$prefix"
rm -rf -- "$stage"
summary "- OpenSSL: Debian Bookworm arm64 **$dev_version** (runtime-loaded TLS backend)"
