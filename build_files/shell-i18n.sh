#!/usr/bin/bash
# Compiles the KDE shell's translations (Avola-OS-KDE-Shell po/<lang>/<domain>.po → .mo) from the commit
# pinned in versions.env – run in the Containerfile's "shelli18n" stage, so gettext's tools (msgfmt)
# never end up in the image. The image stage copies <out dir>/usr/share/locale in (40-look.sh).
#   shell-i18n.sh <out dir>
set -euxo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=versions.env
source "${HERE}/versions.env"
OUT=${1:?usage: shell-i18n.sh <out dir>}
SRC=/tmp/kde-shell
git init -q "${SRC}"
git -C "${SRC}" fetch -q --depth 1 "${KDE_SHELL_REPO}" "${KDE_SHELL_COMMIT}"
git -C "${SRC}" checkout -q FETCH_HEAD
test "$(git -C "${SRC}" rev-parse HEAD)" = "${KDE_SHELL_COMMIT}"

bash "${SRC}/tools/i18n.sh" check
bash "${SRC}/tools/i18n.sh" install "${OUT}/usr/share/locale"
# "Welcome to Avola" tour: pages, pictures and translations belong together (needs gettext, so here)
python3 "${SRC}/tests/welcome-tour-test.py"

# every language that has .po files must come out with all its domains
for lang_dir in "${SRC}"/po/*/; do
    lang=$(basename "${lang_dir}")
    for po in "${lang_dir}"*.po; do
        test -s "${OUT}/usr/share/locale/${lang}/LC_MESSAGES/$(basename "${po%.po}").mo"
    done
    echo "${lang}: $(ls "${OUT}/usr/share/locale/${lang}/LC_MESSAGES" | wc -l) catalogues"
done
