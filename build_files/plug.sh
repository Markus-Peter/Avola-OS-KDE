#!/usr/bin/bash
# PLUG – "Pause Lovely Uplinks Globally" (Linux-Apps app-plug/): engine (Rust), command, window, widget.
# Run by linux-apps.sh in the Containerfile's "linuxapps" stage. A script of its own, with an output folder of
# its own (<out>/plug/usr/…): if PLUG doesn't build, the image is built without it (Markus 2026-12-25).
# cargo loads its libraries from crates.io, pinned with checksums in engine/Cargo.lock (--locked).
#   plug.sh <app-plug source> <out dir>
set -euxo pipefail
APP=$1 OUT=$2
cmake -S "${APP}" -B /tmp/plug-build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build /tmp/plug-build -j"$(nproc)"
DESTDIR="${OUT}/plug" cmake --install /tmp/plug-build
test -x "${OUT}/plug/usr/bin/app-plug"
test -x "${OUT}/plug/usr/libexec/app-plug/plugd"
test -x "${OUT}/plug/usr/libexec/app-plug/window"
