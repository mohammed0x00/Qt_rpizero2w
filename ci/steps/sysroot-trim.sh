#!/usr/bin/env bash
# Remove parts of the image that are never used to cross-compile (docs,
# translations, icons, browsers, caches, boot files). Headers, libraries,
# pkg-config/CMake files, keyrings and the dpkg database are kept.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

before="$(human_size "$ROOT/sysroot")"
cd "$ROOT/sysroot"
rm -rf -- \
    boot/* home/* root/* tmp/* var/tmp/* var/cache/* var/log/* \
    var/lib/apt/lists/* var/backups/* \
    usr/share/doc usr/share/man usr/share/info usr/share/locale \
    usr/share/help usr/share/icons usr/share/themes usr/share/backgrounds \
    usr/share/rpd-wallpaper usr/share/sounds usr/share/fonts usr/share/javascript \
    usr/share/gtk-doc usr/share/lintian usr/share/vim usr/share/plymouth \
    usr/share/scratch* usr/share/thonny usr/share/raspi-ui-overrides \
    usr/lib/chromium usr/lib/chromium-browser usr/lib/firefox usr/lib/firefox-esr \
    usr/lib/libreoffice usr/lib/jvm usr/lib/firmware \
    usr/lib/modules usr/lib/debug
after="$(human_size "$ROOT/sysroot")"
summary "- Sysroot trimmed: $before → **$after**"
