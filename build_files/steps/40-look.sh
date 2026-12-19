#!/usr/bin/bash
# The Gladsheim look: the KDE shell (Markus-Peter/Gladsheim-KDE-shell, at the
# commit pinned in versions.env) plus the defaults every new user starts with.
# Clean KDE for now (Markus 2026-12-15): KDE's Breeze colours and styles; the
# Runes theme, the colour palettes and the logo are out of the image while the
# applets are finished – they stay in Markus-Peter/themes for later. Kept: the
# halo around the dock icons (the shell's "gladsheim" Plasma style).
set -euxo pipefail

# shellcheck source=../versions.env
source "${CTX}/build_files/versions.env"
command -v git >/dev/null || dnf5 -y install --setopt=install_weak_deps=False git

fetch() { # <repo url> <commit> <dir>
    git init -q "$3"
    git -C "$3" fetch -q --depth 1 "$1" "$2"
    git -C "$3" checkout -q FETCH_HEAD
    test "$(git -C "$3" rev-parse HEAD)" = "$2"
}
fetch "${KDE_SHELL_REPO}" "${KDE_SHELL_COMMIT}" /tmp/kde-shell
fetch "${THEMES_REPO}" "${THEMES_COMMIT}" /tmp/themes

# --- KDE shell --------------------------------------------------------------------
bash /tmp/kde-shell/install.sh /

# --- colour-maker (from the themes repo – no theme, only the program) ----------------
# gladsheim-colours calls it for downloaded themes with colour presets (Supernova).
install -d /usr/share/gladsheim/colour-maker
cp -a /tmp/themes/kde-themery/colour-maker/. /usr/share/gladsheim/colour-maker/
find /usr/share/gladsheim/colour-maker -name '__pycache__' -prune -exec rm -rf {} +
# it must run with the image's Python, standard library only, and answer with one JSON line
python3 - <<'PY'
import json, os, subprocess, tempfile
d = tempfile.mkdtemp()
job = {"theme": "supernova", "preset": "ember", "name": "Ember", "own": False, "slug": "ember",
       "from": "ember", "mode": "dark", "colours": {}, "glow": 50, "transparency": 20,
       "ids": {"colorscheme": "SupernovaEmberDark", "aurorae": "supernova-ember-dark",
               "kvantum": "supernova-ember-dark", "plasma": "supernova"}}
open(os.path.join(d, "job.json"), "w").write(json.dumps(job))
r = subprocess.run(["python3", "-I", "/usr/share/gladsheim/colour-maker/colour_maker.py",
                    "--input", os.path.join(d, "job.json"), "--out", os.path.join(d, "out")],
                   capture_output=True, text=True, check=True)
res = json.loads(r.stdout.strip().splitlines()[-1])
assert res["colorscheme"] == "SupernovaEmberDark", res
assert os.path.isfile(os.path.join(d, "out/color-schemes/SupernovaEmberDark.colors"))
print("colour-maker ok:", sorted(res))
PY
# --- Avola OS start-up look (themes repo dist/avola/, Markus 2026-12-19) ----------------
# Logo, app icon, boot menu, boot splash, login and the four Avola wallpapers. Placed here;
# 55-login.sh activates the login, 65-boot.sh the boot menu fonts and the splash,
# gladsheim-grub-sync writes the boot menu to /boot.
A=/tmp/themes/dist/avola
test -f "${A}/README.md"
install -d /usr/share/avola/logo
cp -a "${A}"/logo/*.svg "${A}"/logo/png/*.png /usr/share/avola/logo/
cp -a "${A}/logo/hicolor/." /usr/share/icons/hicolor/
test -f /usr/share/icons/hicolor/256x256/apps/avola-os.png
gtk-update-icon-cache -q -f /usr/share/icons/hicolor 2>/dev/null || true
install -d /usr/share/grub/themes /usr/share/plymouth/themes /usr/share/sddm/themes
rm -rf /usr/share/grub/themes/avola /usr/share/plymouth/themes/avola /usr/share/sddm/themes/avola
cp -a "${A}/grub/avola" /usr/share/grub/themes/avola
cp -a "${A}/plymouth/avola" /usr/share/plymouth/themes/avola
cp -a "${A}/sddm/avola" /usr/share/sddm/themes/avola
AVOLA_WALLPAPERS=(avola-arches avola-thread avola-ripples avola-folded)
for w in "${AVOLA_WALLPAPERS[@]}"; do
    rm -rf "/usr/share/wallpapers/${w}"
    cp -a "${A}/wallpapers/${w}" "/usr/share/wallpapers/${w}"
    test -f "/usr/share/wallpapers/${w}/metadata.json"
    ls "/usr/share/wallpapers/${w}/contents/images/"*.jpg "/usr/share/wallpapers/${w}/contents/images_dark/"*.jpg >/dev/null
done
# The shell's theme ◀ ▶ order for the image's wallpapers (the themes repo ships it; copied as is)
install -d /usr/share/gladsheim
install -m 0644 "${A}/image-wallpapers" /usr/share/gladsheim/image-wallpapers
while read -r w; do
    [[ -z ${w} || ${w} == \#* ]] && continue
    test -f "/usr/share/wallpapers/${w}/metadata.json" || { echo "::error::image-wallpapers names ${w}, which isn't installed"; exit 1; }
done < /usr/share/gladsheim/image-wallpapers
chmod -R u=rwX,go=rX /usr/share/avola /usr/share/grub/themes/avola /usr/share/plymouth/themes/avola \
    /usr/share/sddm/themes/avola /usr/share/wallpapers/avola-*
# Fedora's signed GRUB reads baseline JPEG only – the theme must not need anything else
if grep -n '\.png' /usr/share/grub/themes/avola/theme.txt; then
    echo "::error::the Avola boot menu uses a PNG – Fedora's signed GRUB can't read it"; exit 1
fi

# Default wallpaper for new users: Avola Arches. Plasma takes it from the active global
# theme's defaults ([Wallpaper] Image=) – KDE's own setting, set in the image's global theme.
LNF=$(kreadconfig6 --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage 2>/dev/null || true)
[[ -n ${LNF} ]] || LNF=$(kreadconfig6 --file /usr/share/kdeglobals --group KDE --key LookAndFeelPackage 2>/dev/null || true)
echo "global theme (LookAndFeelPackage): ${LNF:-<KDE default>}"
for d in /usr/share/plasma/look-and-feel/*/contents/defaults; do
    [[ -f ${d} ]] || continue
    pkg=$(basename "$(dirname "$(dirname "${d}")")")
    kwriteconfig6 --file "${d}" --group Wallpaper --key Image avola-arches
    echo "${pkg}: default wallpaper $(kreadconfig6 --file "${d}" --group Wallpaper --key Image)"
    [[ $(kreadconfig6 --file "${d}" --group Wallpaper --key Image) == avola-arches ]]
done

rm -rf /tmp/themes
for f in /usr/bin/gladsheim-theme /usr/bin/gladsheim-layout /usr/bin/gladsheim-buttons \
         /usr/libexec/gladsheim-theme-apps /usr/lib/systemd/user/gladsheim-theme-apps.path \
         /usr/libexec/gladsheim-clip-to-jdownloader \
         /usr/lib/systemd/user/plasma-workspace.target.wants/gladsheim-clip-to-jdownloader.service \
         /usr/bin/gladsheim-caffeine /usr/bin/gladsheim-remind /usr/bin/gladsheim-tiling \
         /usr/bin/gladsheim-power /usr/share/plasma/plasmoids/org.gladsheim.settings/contents/ui/MenuButton.qml \
         /usr/libexec/gladsheim-first-look /usr/share/gladsheim/layouts/top.js \
         /usr/share/gladsheim/layouts/bottom.js /etc/xdg/autostart/gladsheim-first-look.desktop \
         /usr/share/plasma/plasmoids/org.gladsheim.center/metadata.json \
         /usr/bin/gladsheim-look /usr/share/plasma/wallpapers/org.gladsheim.desktop/metadata.json \
         /usr/libexec/gladsheim-claude-tab /usr/share/applications/gladsheim-claude-cli.desktop \
         /usr/share/plasma/plasmoids/org.gladsheim.settings/contents/ui/Panel.qml \
         /usr/bin/gladsheim-wallpaper /usr/libexec/gladsheim-system-look \
         /usr/share/plasma/plasmoids/org.gladsheim.meters/contents/ui/Panel.qml \
         /usr/share/plasma/desktoptheme/gladsheim/widgets/tasks.svg /etc/xdg/plasmarc \
         /usr/bin/gladsheim-colours /usr/bin/gladsheim-sounds /usr/bin/gladsheim-folder-icons \
         /usr/libexec/gladsheim-folder-icons /usr/lib/systemd/user/gladsheim-folder-icons.service \
         /usr/share/plasma/plasmoids/org.gladsheim.settings/contents/ui/ThemeBox.qml \
         /usr/bin/gladsheim-themes /usr/libexec/gladsheim-theme-system \
         /usr/share/plasma/plasmoids/org.gladsheim.settings/contents/ui/DownloadsBox.qml \
         /usr/share/plasma/plasmoids/org.gladsheim.boottable/metadata.json /usr/bin/gladsheim-boottable \
         /usr/share/plasma/plasmoids/org.gladsheim.terminaltable/metadata.json /usr/bin/gladsheim-terminal \
         /usr/share/plasma/plasmoids/org.gladsheim.center/contents/ui/WorldClockBlock.qml \
         /usr/share/plasma/plasmoids/org.gladsheim.center/contents/config/main.xml; do
    test -e "${f}"
done
# Kvantum – the app-controls engine for downloaded themes (Supernova's Glow style; Markus
# 2026-12-15: back in). Only the engine: KDE's Breeze stays the app style until a theme
# switches it (gladsheim-colours). Fedora may split the Qt 6 plugin out → kvantum-qt6.
dnf5 -y install --setopt=install_weak_deps=False kvantum
command -v kvantummanager
find /usr/lib64/qt6/plugins/styles -name '*kvantum*' > /tmp/kv.txt
if [[ ! -s /tmp/kv.txt ]]; then
    dnf5 -y install --setopt=install_weak_deps=False kvantum-qt6 || true
    find /usr/lib64/qt6/plugins/styles -name '*kvantum*' > /tmp/kv.txt
fi
cat /tmp/kv.txt
if [[ ! -s /tmp/kv.txt ]]; then
    echo "::error::Kvantum has no Qt 6 style plugin – KDE apps could not use a theme's app controls"; exit 1
fi
rm -f /tmp/kv.txt

# Default Plasma style: Breeze + the dock-icon halo; splash after login: KDE's own
grep -qx 'name=gladsheim' /etc/xdg/plasmarc
test ! -e /usr/share/plasma/look-and-feel/org.gladsheim.splash
test ! -e /etc/xdg/ksplashrc
test ! -e /usr/share/gladsheim/themes   # no colour palettes → gladsheim-theme uses Breeze
# Background "Bing of the day" (Gladsheim Settings) is KDE's Picture of the Day wallpaper
if [[ ! -d /usr/share/plasma/wallpapers/org.kde.potd ]]; then
    dnf5 -y install --setopt=install_weak_deps=False kdeplasma-addons
fi
test -d /usr/share/plasma/wallpapers/org.kde.potd
# Gladsheim Meters read KDE's sensor service through its QML module
if ! find /usr/lib64/qt6/qml/org/kde/ksysguard/sensors -name qmldir 2>/dev/null | grep -q .; then
    dnf5 -y install --setopt=install_weak_deps=False libksysguard
fi
find /usr/lib64/qt6/qml/org/kde/ksysguard/sensors -name qmldir | grep -q .
command -v ksystemstats || test -x /usr/libexec/ksystemstats || find /usr -name 'ksystemstats*' -type f | grep -q .
# Gladsheim Settings asks for the admin password through pkexec (polkit)
command -v pkexec


# --- Log out / restart / shut down: 5 s countdown instead of 30 ------------------
# The 30 s are hard-coded in Plasma's Logout.qml (no
# setting; KDE's answer is "turn the confirmation off"). Markus wants the
# screen, just shorter: 5 s (2026-12-13). Patched in every copy, so it holds
# whichever global theme is active; the build re-applies it after every Plasma
# update and fails if the line ever changes.
# Where the file lives moved: Plasma 5/early 6 in each Look-and-Feel package
# (look-and-feel/*/contents/logout/), newer Plasma 6 in the desktop shell
# package (shells/org.kde.plasma.desktop/contents/logout/) – so search all.
mapfile -t LOGOUT < <(find /usr/share/plasma /usr/share/kwin /usr/share/kwin-wayland \
                          -path '*logout*' -name 'Logout.qml' 2>/dev/null | sort)
printf 'Logout screen file: %s\n' "${LOGOUT[@]}"
if (( ${#LOGOUT[@]} == 0 )); then
    echo "::error::no Logout.qml found – where does Plasma keep the logout screen now?"
    find /usr/share/plasma -iname '*logout*' | head -20
    exit 1
fi
for f in "${LOGOUT[@]}"; do
    sed -i -E 's/(property (real|int) timeout:) 30$/\1 5/' "${f}"
    echo "${f}: $(grep -oE 'property (real|int) timeout: [0-9]+' "${f}" || echo 'no timeout line')"
done
n5=$(grep -lE 'property (real|int) timeout: 5$' "${LOGOUT[@]}" | wc -l)
if (( n5 == 0 )); then
    echo "::error::no Logout.qml has the timeout line any more – check how Plasma counts down now"
    exit 1
fi
if grep -lE 'property (real|int) timeout: 30$' "${LOGOUT[@]}"; then
    echo "::error::a Logout.qml still has the 30 s countdown"; exit 1
fi

# --- Firefox: allow a colour file (for when colour themes come back), Firefox's own start page
# Firefox ignores the KDE colours; gladsheim-theme (KDE shell) writes the
# palette into userChrome.css/userContent.css of each profile, which Firefox
# only reads with this pref. Home page: Firefox Home instead of Fedora's start
# page ("based on Fedora", not Fedora). Both only defaults – users can change.
# (python3: also needed at run time by gladsheim-theme-apps)
dnf5 -y install --setopt=install_weak_deps=False python3
if rpm -q firefox >/dev/null 2>&1; then
    install -d /etc/firefox/policies
    cat > /etc/firefox/policies/policies.json <<'EOF'
{
  "policies": {
    "Preferences": {
      "toolkit.legacyUserProfileCustomizations.stylesheets": { "Value": true, "Status": "default" },
      "browser.startup.homepage": { "Value": "about:home", "Status": "default" }
    }
  }
}
EOF
    python3 -m json.tool /etc/firefox/policies/policies.json >/dev/null
    # A policies.json in Firefox's distribution folder would win – merge into it
    for d in /usr/lib64/firefox/distribution /usr/lib/firefox/distribution; do
        if [[ -f ${d}/policies.json ]]; then
            python3 - "${d}/policies.json" /etc/firefox/policies/policies.json <<'PY'
import json, sys
dist, ours = sys.argv[1], sys.argv[2]
a = json.load(open(dist)); b = json.load(open(ours))
prefs = a.setdefault("policies", {}).setdefault("Preferences", {})
prefs.update(b["policies"]["Preferences"])
json.dump(a, open(dist, "w"), indent=2)
print("merged into", dist)
PY
        fi
    done
else
    echo "::warning::Firefox not in the image – no Firefox policies written"
fi

# --- Kröhnkite: automatic tiling, off until switched on ---------------------------
# Built in the Containerfile's "krohnkite" stage (pinned commit, see
# build_files/krohnkite.sh); the Center widget's tiling toggle and
# gladsheim-tiling switch it on and off.
test -f /krohnkite/krohnkite/metadata.json
rm -rf /usr/share/kwin/scripts/krohnkite
install -d /usr/share/kwin/scripts
cp -r /krohnkite/krohnkite /usr/share/kwin/scripts/krohnkite
chmod -R u=rwX,go=rX /usr/share/kwin/scripts/krohnkite
test -f /usr/share/kwin/scripts/krohnkite/contents/code/script.js

# --- Defaults for every user ---------------------------------------------------------
# Colours: KDE's own Breeze (no Gladsheim kdeglobals any more)
rm -f /etc/xdg/kdeglobals

# Window buttons right (Windows style), 4 workspaces in a row
cat > /etc/xdg/kwinrc <<'EOF'
[org.kde.kdecoration2]
ButtonsOnLeft=M
ButtonsOnRight=IAX

[Desktops]
Number=4
Rows=1
EOF

# Konsole: the Gladsheim profile (used by the terminal table) in KDE's Breeze colours
install -d /usr/share/konsole
cat > /usr/share/konsole/Gladsheim.profile <<EOF
[Appearance]
ColorScheme=Breeze

[General]
Name=Gladsheim
Parent=FALLBACK/
EOF
printf '[Desktop Entry]\nDefaultProfile=Gladsheim.profile\n' > /etc/xdg/konsolerc

# What went into the image
install -d /usr/share/gladsheim
echo "kde-shell ${KDE_SHELL_COMMIT}" > /usr/share/gladsheim/look-versions
rm -rf /tmp/kde-shell
