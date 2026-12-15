#!/usr/bin/bash
# Builds the Bootc Image Switcher (Markus-Peter/Linux-Apps, folder bootc-image-switcher/)
# from the commit pinned in versions.env – run in the Containerfile's "linuxapps" stage,
# so the compiler and Qt headers never end up in the image. Only the installed files
# (binary, backend/helper scripts, polkit actions, timer, desktop file) are copied over by
# steps/47-image-switcher.sh. Runtime needs only Qt 6 QML, which Kinoite has.
#   linux-apps.sh <out dir>    → <out dir>/root/usr/…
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
