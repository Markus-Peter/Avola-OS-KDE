#!/usr/bin/bash
# Avola's window frame (Avola-OS-KDE-Shell window-frame/, Markus 2026-12-26): KDE's Breeze frame with line, square and
# cross in soft circles – a KWin decoration of its own, org.avola.breeze, compiled here against this Fedora's Plasma.
# Run in the Containerfile's "windowframe" stage. It must NEVER stop the image: if anything fails (a package name, the
# patch no longer fits, no network), <out> stays empty, a warning says so, and the image keeps KDE's Breeze.
#   window-frame.sh <out dir>   → <out>/usr/…/org.kde.kdecoration3/org.avola.breeze.so + <out>/version (Plasma's)
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${1:?usage: window-frame.sh <out dir>}
mkdir -p "${OUT}"
if [[ ${2:-} == build ]]; then
    set -ex
    # shellcheck source=versions.env
    source "${HERE}/versions.env"
    # dnf5-plugins: "dnf5 download"; tar, xz: Breeze's source archive
    dnf5 -y install --setopt=install_weak_deps=False git cmake gcc-c++ patch cpio tar xz findutils dnf5-plugins \
        extra-cmake-modules qt6-qtbase-devel kdecoration-devel kf6-kcoreaddons-devel kf6-kconfig-devel \
        kf6-kguiaddons-devel kf6-ki18n-devel kf6-kiconthemes-devel kf6-kcolorscheme-devel
    SRC=/tmp/kde-shell
    git init -q "${SRC}"
    git -C "${SRC}" fetch -q --depth 1 "${KDE_SHELL_REPO}" "${KDE_SHELL_COMMIT}"
    git -C "${SRC}" checkout -q FETCH_HEAD
    test "$(git -C "${SRC}" rev-parse HEAD)" = "${KDE_SHELL_COMMIT}"
    # Fedora's source package also holds breeze-….tar.xz.sig; fedora.sh's "tar.*" took both (build of 26 Dec 2026).
    # Does nothing once the shell repo's script names the archive itself.
    sed -i 's/breeze-"${ver}"\.tar\.\* -C/breeze-"${ver}".tar.xz -C/' "${SRC}/window-frame/fedora.sh"
    # Without a version, KDE's build tools (ECM) take Qt 5 and stop: "No Qt5 qmake executable found" (26 Dec 2026)
    sed -i 's/find_package(ECM REQUIRED/find_package(ECM 6.0 REQUIRED/' "${SRC}/window-frame/CMakeLists.txt"
    bash "${SRC}/window-frame/fedora.sh" "${OUT}"
    exit 0
fi
if timeout 20m bash "$0" "${OUT}" build && [[ -s ${OUT}/version ]]; then
    echo "Avola's window frame: built for Plasma $(cat "${OUT}/version")"
else
    find "${OUT}" -mindepth 1 -delete
    echo "::warning::Avola's window frame was not built – this image keeps KDE's Breeze title bar"
fi
exit 0
