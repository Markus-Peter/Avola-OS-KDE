#!/usr/bin/bash
# Builds the Burn My Windows KWin effects (Schneegans/Burn-My-Windows, Markus 2026-12-20: window
# effects option B) from the commit pinned in versions.env – run in the Containerfile's
# "burnmywindows" stage, so gettext and perl never end up in the image. Upstream's kwin/build.sh
# only fills templates: the effects are plain JavaScript + GLSL shaders, nothing is compiled.
#   burn-my-windows.sh <out dir>  → <out dir>/effects/kwin6_effect_*/ (KWin/Effect packages)
#                                    <out dir>/licenses/ (upstream's LICENSES folder)
# Every effect is checked here, so a broken one never reaches the image.
set -euxo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=versions.env
source "${HERE}/versions.env"
OUT=${1:?usage: burn-my-windows.sh <out dir>}
SRC=/tmp/burn-my-windows

git init -q "${SRC}"
git -C "${SRC}" fetch -q --depth 1 "${BURN_MY_WINDOWS_REPO}" "${BURN_MY_WINDOWS_COMMIT}"
git -C "${SRC}" checkout -q FETCH_HEAD
test "$(git -C "${SRC}" rev-parse HEAD)" = "${BURN_MY_WINDOWS_COMMIT}"

bash "${SRC}/kwin/build.sh"

# The effects Avola settings offers (Burn My Windows' own "glide" is left out – KDE has Glide).
# Folder and Id use underscores: energize-a → kwin6_effect_energize_a.
NICKS="tv tv-glitch glitch fire pixelate hexagon portal doom energize-a energize-b incinerate
       pixel-wheel pixel-wipe rgbwarp team-rocket wisps aura-glow focus"
mkdir -p "${OUT}/effects" "${OUT}/licenses"
for nick in ${NICKS}; do
    id=kwin6_effect_${nick//-/_}
    d=${SRC}/kwin/_build/${id}
    test -d "${d}" || { echo "missing effect ${id}"; exit 1; }
    python3 -I - "${d}/metadata.json" "${id}" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
assert m["KPackageStructure"] == "KWin/Effect", m.get("KPackageStructure")
assert m["KPlugin"]["Id"] == sys.argv[2], (m["KPlugin"]["Id"], sys.argv[2])
assert m["X-Plasma-MainScript"] == "code/main.js"
PY
    test -s "${d}/contents/code/main.js"
    ls "${d}"/contents/shaders/*.frag > /dev/null
    # every shader main.js asks for is there
    grep -o '[A-Za-z0-9_-]*\.frag' "${d}/contents/code/main.js" | sort -u | while read -r f; do
        test -s "${d}/contents/shaders/${f}" || { echo "${id}: missing shader ${f}"; exit 1; }
    done
    cp -a "${d}" "${OUT}/effects/${id}"
done
cp -a "${SRC}/LICENSES/." "${OUT}/licenses/"
test -s "${OUT}/licenses/GPL-3.0-or-later.txt" && test -s "${OUT}/licenses/MIT.txt"
echo "Burn My Windows $(git -C "${SRC}" rev-parse --short HEAD): $(ls "${OUT}/effects" | wc -l) effects"
