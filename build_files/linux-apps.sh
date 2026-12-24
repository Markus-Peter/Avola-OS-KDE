#!/usr/bin/bash
# Builds Markus's own apps from Markus-Peter/Linux-Apps at the commit pinned in versions.env –
# run in the Containerfile's "linuxapps" stage, so the compiler and Qt headers never end up in
# the image. Only the installed files are copied over:
#   bootc-image-switcher/  Bootc Image Switcher → steps/47-image-switcher.sh
#   ptla/                  PTLA-portal ("Portal to Lovely Apps", Markus 2026-12-20) → steps/70-ptla.sh
#   app-plug/              PLUG (Markus 2026-12-25) → steps/48-plug.sh; own script, not a blocker
# Runtime needs only Qt 6 QML (Quick, Controls, Layouts), which Kinoite has.
#   linux-apps.sh <out dir>    → <out dir>/root/usr/…, <out dir>/root/etc/…
set -euxo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=versions.env
source "${HERE}/versions.env"
OUT=${1:?usage: linux-apps.sh <out dir>}
SRC=/tmp/linux-apps

git init -q "${SRC}"
git -C "${SRC}" fetch -q --depth 1 "${LINUX_APPS_REPO}" "${LINUX_APPS_COMMIT}"
git -C "${SRC}" checkout -q FETCH_HEAD
test "$(git -C "${SRC}" rev-parse HEAD)" = "${LINUX_APPS_COMMIT}"

APP="${SRC}/bootc-image-switcher"
cmake -S "${APP}" -B /tmp/bis-build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build /tmp/bis-build -j"$(nproc)"
DESTDIR="${OUT}/root" cmake --install /tmp/bis-build
test -x "${OUT}/root/usr/bin/bootc-image-switcher"
test -x "${OUT}/root/usr/libexec/bootc-image-switcher/helper"

# PTLA-portal – installs /usr/bin/ptla, /usr/libexec/ptla/backend, /usr/share/ptla/…, its menu entry
# and /etc/xdg/autostart/ptla-first-login.desktop (absolute in its CMakeLists, so under DESTDIR too)
APP="${SRC}/ptla"
cmake -S "${APP}" -B /tmp/ptla-build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build /tmp/ptla-build -j"$(nproc)"
DESTDIR="${OUT}/root" cmake --install /tmp/ptla-build
test -x "${OUT}/root/usr/bin/ptla"
test -x "${OUT}/root/usr/libexec/ptla/backend"
test -f "${OUT}/root/usr/share/ptla/catalogue/pages.json"
test -f "${OUT}/root/etc/xdg/autostart/ptla-first-login.desktop"
test -f "${OUT}/root/etc/xdg/autostart/ptla-retint.desktop"

# PLUG – if it doesn't build, the image comes without it (48-plug.sh says so in the log)
if ! bash "${HERE}/plug.sh" "${SRC}/app-plug" "${OUT}"; then
    echo "::warning::PLUG did not build – the image is built without it"
    rm -rf "${OUT}/plug"
fi
mkdir -p "${OUT}/plug"
