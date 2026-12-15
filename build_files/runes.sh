#!/usr/bin/bash
# Builds the Runes theme parts with the KDE-Themery generators of the themes
# repo, at the commit pinned in versions.env. Runs in its own Containerfile
# stage: Python, PySide6, ffmpeg and friends stay in that stage – only the
# finished theme files (and the pack's parts map, pack.json) reach the image.
#   runes.sh <out dir>
# Output: <out>/parts/<part>/<id>/… and <out>/pack.json (40-look.sh installs it).
set -euxo pipefail

OUT=${1:?usage: runes.sh <out dir>}
# shellcheck source=versions.env
source "$(dirname "$0")/versions.env"

dnf5 -y install --setopt=install_weak_deps=False \
    git python3 python3-numpy python3-scipy python3-pillow python3-opencv \
    python3-cairocffi python3-pyside6 ffmpeg-free librsvg2-tools rsms-inter-fonts \
    fontconfig mesa-libGL mesa-libEGL libxkbcommon

SRC=/tmp/themes
git init -q "${SRC}"
git -C "${SRC}" fetch -q --depth 1 "${THEMES_REPO}" "${THEMES_COMMIT}"
git -C "${SRC}" checkout -q FETCH_HEAD
test "$(git -C "${SRC}" rev-parse HEAD)" = "${THEMES_COMMIT}"

# The generators draw with Qt – no screen here
export QT_QPA_PLATFORM=offscreen
cd "${SRC}/kde-themery/generators"
python3 -m themery list
# Icons are left out for now: their source (the original app icons) is not in
# git. Without them the icon switch keeps KDE's Breeze icons.
for part in colours plasma decoration kvantum cursors grub plymouth sddm lock splash sounds; do
    echo "::group::Runes part ${part}"
    python3 -m themery build runes --part "${part}" --out "${OUT}/parts"
    echo "::endgroup::"
done
install -Dm644 "${SRC}/packs/runes/pack.json" "${OUT}/pack.json"

# Every id the parts map names (except icons and KDE's own Breeze ones) must
# have been built – fail here, not later in a half-themed image.
python3 - "${OUT}" <<'PY'
import json, os, sys
out = sys.argv[1]
pack = json.load(open(os.path.join(out, "pack.json")))
folder = {"plasma-style": "plasma", "decoration": "aurorae", "kvantum": "kvantum",
          "cursors": "cursors", "sounds": "sounds", "grub": "grub", "plymouth": "plymouth",
          "sddm": "sddm", "lock": "lock", "splash": "splash"}
missing = []
for part, sub in folder.items():
    spec = pack["parts"][part]
    for level in ("std1", "std2", "runes"):
        entry = spec.get(level) or {}
        ids = list((entry.get("ids") or {}).values()) or ([entry["id"]] if "id" in entry else [])
        for i in ids:
            if i in ("default", "breeze_cursors", "breeze", "breeze-dark"):
                continue
            if not os.path.isdir(os.path.join(out, "parts", sub, i)):
                missing.append(f"{part}/{level}: {sub}/{i}")
    for extra in (spec.get("extras") or {}).values():
        for e in extra:
            if not os.path.isdir(os.path.join(out, "parts", sub, e["id"])):
                missing.append(f"{part}/extra: {sub}/{e['id']}")
for s in pack["parts"]["colours"]["schemes"]:
    if not os.path.isfile(os.path.join(out, "parts", "colours", s["theme-text"] + ".colors")):
        missing.append("colours: " + s["theme-text"])
if missing:
    sys.exit("::error::Runes parts missing after the build:\n  " + "\n  ".join(missing))
print("Runes: every part in pack.json was built")
PY
du -sh "${OUT}/parts"/* "${OUT}/parts"
rm -rf "${SRC}"
