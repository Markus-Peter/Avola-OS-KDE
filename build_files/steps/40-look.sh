#!/usr/bin/bash
# The Avola look: the KDE shell (Markus-Peter/Avola-OS-KDE-Shell, at the
# commit pinned in versions.env) plus the defaults every new user starts with.
# Clean KDE for now (Markus 2026-12-15): KDE's Breeze colours and styles; the
# Runes theme, the colour palettes and the logo are out of the image while the
# applets are finished – they stay in Markus-Peter/themes for later. Kept: the
# halo around the dock icons (the shell's "avola" Plasma style). Avola rename (Markus
# 2026-12-19): the shell's commands are avola-* (gladsheim-* stay as logging stand-ins for now),
# its widgets org.avola.*, its files under /usr/share/avola (shell docs/avola-rename.md).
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

# Translations (Markus 2026-12-23: 9 languages): install.sh can't compile them here (no msgfmt in the
# image), the "shelli18n" stage did – copy its .mo files in. Avola follows KDE's language setting.
cp -a /shelli18n/usr/share/locale/. /usr/share/locale/
for lang in de it fr es pt_BR hi zh_CN ru en_US; do
    test -s "/usr/share/locale/${lang}/LC_MESSAGES/avola-shell.mo"
    # en_US only carries the few texts that differ from the English source (the shelli18n stage already
    # checked that every .po was compiled); the other languages translate all five widgets
    [[ ${lang} == en_US ]] && continue
    n=$(find "/usr/share/locale/${lang}/LC_MESSAGES" -name 'plasma_applet_org.avola.*.mo' | wc -l)
    ((n >= 5)) || { echo "::error::${lang}: only ${n} Avola widget catalogues"; exit 1; }
done
# …and at run time: the bash commands call gettext (gettext-runtime), and glibc only translates in a
# locale it has (LANGUAGE is ignored under C, and without the langpack)
command -v gettext >/dev/null || dnf5 -y install --setopt=install_weak_deps=False gettext-runtime
command -v gettext
if ! rpm -q glibc-all-langpacks >/dev/null; then
    dnf5 -y install --setopt=install_weak_deps=False \
        glibc-langpack-{de,it,fr,es,pt,hi,zh,ru,en}
fi
have=$(locale -a)
for l in de_DE it_IT fr_FR es_ES pt_BR hi_IN zh_CN ru_RU en_US; do
    grep -qi "^${l}\.utf-\?8$" <<<"${have}" || { echo "::error::glibc locale ${l}.UTF-8 missing"; exit 1; }
done

# --- colour-maker (from the themes repo – no theme, only the program) ----------------
# avola-colours calls it for downloaded themes with colour presets (Supernova).
install -d /usr/share/avola/colour-maker
cp -a /tmp/themes/kde-themery/colour-maker/. /usr/share/avola/colour-maker/
find /usr/share/avola/colour-maker -name '__pycache__' -prune -exec rm -rf {} +
# it must run with the image's Python, standard library only, and answer with one JSON line
python3 - <<'PY'
import json, os, subprocess, tempfile
d = tempfile.mkdtemp()
job = {"theme": "supernova", "preset": "ember", "name": "Ember", "own": False, "slug": "ember",
       "from": "ember", "mode": "dark", "colours": {}, "glow": 50, "transparency": 20,
       "ids": {"colorscheme": "SupernovaEmberDark", "aurorae": "supernova-ember-dark",
               "kvantum": "supernova-ember-dark", "plasma": "supernova"}}
open(os.path.join(d, "job.json"), "w").write(json.dumps(job))
r = subprocess.run(["python3", "-I", "/usr/share/avola/colour-maker/colour_maker.py",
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
# avola-grub-sync writes the boot menu to /boot.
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
# The user's look on the login (Avola settings → Login screen, Markus 2026-12-20): SDDM reads
# theme.conf.user next to theme.conf; it lives in /var/lib/avola/login, written only by the root
# helper avola-login-sync. Until then the link points nowhere and the login is Avola's own.
grep -q 'config.wallpaper' /usr/share/sddm/themes/avola/Main.qml
ln -sfn /var/lib/avola/login/theme.conf.user /usr/share/sddm/themes/avola/theme.conf.user
[[ $(readlink /usr/share/sddm/themes/avola/theme.conf.user) == /var/lib/avola/login/theme.conf.user ]]
AVOLA_WALLPAPERS=(avola-arches avola-thread avola-ripples avola-folded)
for w in "${AVOLA_WALLPAPERS[@]}"; do
    rm -rf "/usr/share/wallpapers/${w}"
    cp -a "${A}/wallpapers/${w}" "/usr/share/wallpapers/${w}"
    test -f "/usr/share/wallpapers/${w}/metadata.json"
    ls "/usr/share/wallpapers/${w}/contents/images/"*.jpg "/usr/share/wallpapers/${w}/contents/images_dark/"*.jpg >/dev/null
done
# The shell's theme ◀ ▶ order for the image's wallpapers (the themes repo ships it; copied as is)
install -d /usr/share/avola
install -m 0644 "${A}/image-wallpapers" /usr/share/avola/image-wallpapers
while read -r w; do
    [[ -z ${w} || ${w} == \#* ]] && continue
    test -f "/usr/share/wallpapers/${w}/metadata.json" || { echo "::error::image-wallpapers names ${w}, which isn't installed"; exit 1; }
done < /usr/share/avola/image-wallpapers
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

# --- Splash after login: Avola's (Markus 2026-12-19, claude/avola-lock-and-afterlogin-handover.md)
# The boot splash's look – logo + tagline, a gold line that fills while Plasma starts. A KDE
# Look-and-Feel package with only a splash; set as KSplash's default for every user (KDE's own
# setting, a user can still pick another in System Settings → Splash Screen). The shell's install
# removes an older ksplashrc, so this runs after it.
rm -rf /usr/share/plasma/look-and-feel/avola-afterlogin
cp -a /tmp/themes/dist/avola/lookandfeel/avola-afterlogin /usr/share/plasma/look-and-feel/avola-afterlogin
chmod -R u=rwX,go=rX /usr/share/plasma/look-and-feel/avola-afterlogin
python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); assert m["KPlugin"]["Id"]=="avola-afterlogin" and m["KPackageStructure"]=="Plasma/LookAndFeel"' \
    /usr/share/plasma/look-and-feel/avola-afterlogin/metadata.json
test -f /usr/share/plasma/look-and-feel/avola-afterlogin/contents/splash/Splash.qml
test -f /usr/share/plasma/look-and-feel/avola-afterlogin/contents/splash/images/logo-tagline.svg
kwriteconfig6 --file /etc/xdg/ksplashrc --group KSplash --key Engine KSplashQML
kwriteconfig6 --file /etc/xdg/ksplashrc --group KSplash --key Theme avola-afterlogin
# At a user's FIRST login KDE takes the splash from the global theme's own defaults: startplasma copies them to
# ~/.config/kdedefaults and reads that before /etc/xdg (Markus 2026-12-25: KDE's symbols after a fresh install).
# So Avola's splash is set there too, like the default wallpaper above. A user's own choice still wins.
n=0
for d in /usr/share/plasma/look-and-feel/*/contents/defaults; do
    [[ -f ${d} ]] || continue
    kwriteconfig6 --file "${d}" --group ksplashrc --group KSplash --key Theme avola-afterlogin
    [[ $(kreadconfig6 --file "${d}" --group ksplashrc --group KSplash --key Theme) == avola-afterlogin ]]
    n=$((n + 1))
done
echo "splash at the first login: avola-afterlogin in ${n} global themes"
((n >= 1)) || { echo "::error::no global theme found – KDE's splash would show at the first login"; exit 1; }

# --- Avola's default look: the "avola" palette (Markus 2026-12-19, project doc
# claude/avola-default-look-handover.md) – dark surfaces + Avola gold, light with #B08A1E.
# Only this one palette; every other palette stays out of the image ("clean KDE", 2026-12-15).
# avola-theme reads env/ and gtk/ under /usr/share/avola/themes and applies KDE's colour scheme and
# Konsole's by name; the shell sets AvolaDark + Avola gold for new users and on "Use" → Avola.
P=/usr/share/avola/themes
install -d "${P}/env" /usr/share/color-schemes /usr/share/konsole
for mode in dark light; do
    install -m 0644 "/tmp/themes/dist/env/avola-${mode}.env" "${P}/env/"
    install -d "${P}/gtk/avola-${mode}"
    install -m 0644 "/tmp/themes/dist/gtk/avola-${mode}/gtk-3.0.css" "/tmp/themes/dist/gtk/avola-${mode}/gtk-4.0.css" \
        "${P}/gtk/avola-${mode}/"
done
install -m 0644 /tmp/themes/dist/kde/AvolaDark.colors /tmp/themes/dist/kde/AvolaLight.colors /usr/share/color-schemes/
install -m 0644 /tmp/themes/dist/konsole/AvolaDark.colorscheme /tmp/themes/dist/konsole/AvolaLight.colorscheme \
    /usr/share/konsole/
grep -qx 'ID=AvolaDark' "${P}/env/avola-dark.env"
grep -qx "ACCENT='#E6C15A'" "${P}/env/avola-dark.env"
grep -qx 'ID=AvolaLight' "${P}/env/avola-light.env"
grep -qx "ACCENT='#B08A1E'" "${P}/env/avola-light.env"
grep -qx 'ColorScheme=AvolaDark' /usr/share/color-schemes/AvolaDark.colors
grep -qx 'ColorScheme=AvolaLight' /usr/share/color-schemes/AvolaLight.colors

rm -rf /tmp/themes
for f in /usr/bin/avola-theme /usr/bin/avola-layout /usr/bin/avola-buttons \
         /usr/libexec/avola-theme-apps /usr/lib/systemd/user/avola-theme-apps.path \
         /usr/libexec/avola-clip-to-jdownloader \
         /usr/lib/systemd/user/plasma-workspace.target.wants/avola-clip-to-jdownloader.service \
         /usr/bin/avola-caffeine /usr/bin/avola-speakers-awake /usr/bin/avola-remind /usr/bin/avola-tiling \
         /usr/bin/avola-power /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/MenuButton.qml \
         /usr/libexec/avola-first-look /usr/share/avola/layouts/top.js \
         /usr/share/avola/layouts/bottom.js /etc/xdg/autostart/avola-first-look.desktop \
         /usr/share/plasma/plasmoids/org.avola.center/metadata.json \
         /usr/bin/avola-look /usr/share/plasma/wallpapers/org.avola.desktop/metadata.json \
         /usr/libexec/avola-claude-tab /usr/share/applications/avola-claude-cli.desktop \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/Panel.qml \
         /usr/bin/avola-wallpaper /usr/libexec/avola-system-look \
         /usr/share/plasma/plasmoids/org.avola.meters/contents/ui/Panel.qml \
         /usr/share/plasma/desktoptheme/avola/widgets/tasks.svg /etc/xdg/plasmarc \
         /usr/bin/avola-colours /usr/bin/avola-sounds /usr/bin/avola-folder-icons \
         /usr/libexec/avola-folder-icons /usr/lib/systemd/user/avola-folder-icons.service \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/ThemeBox.qml \
         /usr/bin/avola-themes /usr/libexec/avola-theme-system \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/ThemeGallery.qml \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/WatchBox.qml \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/EffectsBox.qml /usr/bin/avola-effects \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/BarColoursBox.qml /usr/bin/avola-partner \
         /usr/bin/avola-motion-split /usr/share/plasma/wallpapers/org.avola.desktop/contents/ui/Meteor.qml \
         /usr/share/plasma/wallpapers/org.avola.desktop/contents/shaders/motion.frag.qsb \
         /usr/share/plasma/wallpapers/org.avola.desktop/contents/shaders/particles.frag.qsb \
         /usr/share/plasma/wallpapers/org.avola.desktop/contents/ui/AccentScene.qml \
         /usr/share/plasma/wallpapers/org.avola.desktop/contents/shaders/accent.frag.qsb \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/Sleek.qml \
         /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/GlowStrip.qml \
         /usr/bin/avola-applets /usr/bin/avola-glow \
         /usr/share/plasma/plasmoids/org.avola.boottable/metadata.json /usr/bin/avola-boottable \
         /usr/share/plasma/plasmoids/org.avola.terminaltable/metadata.json /usr/bin/avola-terminal \
         /usr/share/plasma/plasmoids/org.avola.center/contents/ui/WorldClockBlock.qml \
         /usr/share/plasma/plasmoids/org.avola.center/contents/config/main.xml \
         /usr/libexec/avola-rename-migrate /etc/xdg/plasma-workspace/env/avola-rename.sh \
         /usr/bin/avola-dock /usr/bin/gladsheim-dock /usr/libexec/gladsheim-system-look; do
    test -e "${f}"
done
# The old names are stand-ins that run the new command (shell install.sh, Avola rename)
grep -q 'exec /usr/bin/avola-dock' /usr/bin/gladsheim-dock
test ! -e /usr/share/plasma/plasmoids/org.gladsheim.center
# Kvantum – the app-controls engine for downloaded themes (Supernova's Glow style; Markus
# 2026-12-15: back in). Only the engine: KDE's Breeze stays the app style until a theme
# switches it (avola-colours). Fedora may split the Qt 6 plugin out → kvantum-qt6.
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

# Default Plasma style: Breeze + the dock-icon halo; splash after login: Avola's (avola-afterlogin)
grep -qx 'name=avola' /etc/xdg/plasmarc
test ! -e /usr/share/plasma/look-and-feel/org.gladsheim.splash
[[ $(kreadconfig6 --file /etc/xdg/ksplashrc --group KSplash --key Theme) == avola-afterlogin ]]
# Only Avola's own palette is in the image (avola-dark/light); no other palettes
ls /usr/share/avola/themes/env > /tmp/palettes.txt
[[ $(tr '\n' ' ' < /tmp/palettes.txt) == "avola-dark.env avola-light.env " ]] \
    || { echo "::error::unexpected palettes in the image: $(cat /tmp/palettes.txt)"; exit 1; }
rm -f /tmp/palettes.txt
# Background "Bing of the day" (Avola settings) is KDE's Picture of the Day wallpaper
if [[ ! -d /usr/share/plasma/wallpapers/org.kde.potd ]]; then
    dnf5 -y install --setopt=install_weak_deps=False kdeplasma-addons
fi
test -d /usr/share/plasma/wallpapers/org.kde.potd
# Avola Meters read KDE's sensor service through its QML module
if ! find /usr/lib64/qt6/qml/org/kde/ksysguard/sensors -name qmldir 2>/dev/null | grep -q .; then
    dnf5 -y install --setopt=install_weak_deps=False libksysguard
fi
find /usr/lib64/qt6/qml/org/kde/ksysguard/sensors -name qmldir | grep -q .
test -x /usr/bin/avola-motion-split            # Midgard's living wallpapers (shell c6f3517)
# Shell 7acffc6: calm mode and fastfetch's Doorway mark (fastfetch itself comes from PTLA-portal)
[[ $(HOME=/tmp /usr/bin/avola-animations status) == on ]]
test -f /etc/xdg/fastfetch/config.jsonc
[[ $(HOME=/tmp /usr/bin/avola-fastfetch-logo --plain | wc -l) -eq 13 ]]
test -f /usr/share/plasma/plasmoids/org.avola.terminaltable/contents/ui/Glyph.qml
# Shell 60984d3: lock button, side panels (KDE's Quick launch widget), the menu's switches at login,
# world clock
test -x /usr/bin/avola-lock && test -x /usr/bin/avola-sidepanels && test -x /usr/libexec/avola-menu-login
# Desktop icons (Avola settings → Desktop, off by default; claude/next-pins-2026-12-25-midday-handover.md)
test -x /usr/bin/avola-desktop-icons
# Bar and dock on every screen, workspaces per screen (claude/next-pins-2026-12-26-dropbox-screens-handover.md)
test -x /usr/bin/avola-workspaces
test -f /etc/xdg/autostart/avola-menu-login.desktop
# KDE's Quick launch widget (side panels): Plasma 6 installs widgets with C++ code as a plugin file
# (a plain test – `ls` of two paths exits 2 when one is missing, which fails a pipe under pipefail)
if [[ -f /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.quicklaunch.so ]]; then echo "Quick launch: plugin"
elif [[ -d /usr/share/plasma/plasmoids/org.kde.plasma.quicklaunch ]]; then echo "Quick launch: plasmoid folder"
else echo "::error::KDE's Quick launch widget is missing"; exit 1; fi
test -f /usr/share/plasma/plasmoids/org.avola.center/contents/shaders/night.frag.qsb
test -f /usr/share/plasma/plasmoids/org.avola.settings/contents/ui/SidePanelsBox.qml
grep -q 'nudge)' /usr/bin/avola-dock                # halo nudge (shell 3fe6cd6)
command -v ksystemstats || test -x /usr/libexec/ksystemstats || find /usr -name 'ksystemstats*' -type f | grep -q .
# Avola settings asks for the admin password through pkexec (polkit)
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
# Firefox ignores the KDE colours; avola-theme (KDE shell) writes the
# palette into userChrome.css/userContent.css of each profile, which Firefox
# only reads with this pref. Home page: Firefox Home instead of Fedora's start
# page ("based on Fedora", not Fedora). Both only defaults – users can change.
# (python3: also needed at run time by avola-theme-apps)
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
# avola-tiling switch it on and off.
test -f /krohnkite/krohnkite/metadata.json
rm -rf /usr/share/kwin/scripts/krohnkite
install -d /usr/share/kwin/scripts
cp -r /krohnkite/krohnkite /usr/share/kwin/scripts/krohnkite
chmod -R u=rwX,go=rX /usr/share/kwin/scripts/krohnkite
test -f /usr/share/kwin/scripts/krohnkite/contents/code/script.js

# --- Burn My Windows KWin effects (Markus 2026-12-20, window effects option B) -------------------
# Built and checked in the Containerfile's burnmywindows stage (build_files/burn-my-windows.sh).
# Avola settings → Desktop → Effects switches them with KDE's own settings; nothing is on by default
# (every effect has EnabledByDefault false). Licences kept with them.
ls /burnmywindows/effects/kwin6_effect_* > /dev/null
install -d /usr/share/kwin/effects /usr/share/licenses/burn-my-windows
for d in /burnmywindows/effects/kwin6_effect_*; do
    rm -rf "/usr/share/kwin/effects/$(basename "${d}")"
    cp -r "${d}" /usr/share/kwin/effects/
done
cp -r /burnmywindows/licenses/. /usr/share/licenses/burn-my-windows/
chmod -R u=rwX,go=rX /usr/share/kwin/effects /usr/share/licenses/burn-my-windows
n=$(ls -d /usr/share/kwin/effects/kwin6_effect_* | wc -l)
echo "Burn My Windows: ${n} effects"
[[ ${n} -eq 18 ]] || { echo "::error::expected 18 Burn My Windows effects, got ${n}"; exit 1; }
if grep -l '"EnabledByDefault": true' /usr/share/kwin/effects/kwin6_effect_*/metadata.json; then
    echo "::error::a Burn My Windows effect would be on by default"; exit 1
fi
test -s /usr/share/licenses/burn-my-windows/GPL-3.0-or-later.txt

# --- Defaults for every user ---------------------------------------------------------
# Colours: KDE's own Breeze (no kdeglobals of our own any more)
rm -f /etc/xdg/kdeglobals

# Window buttons right (Windows style), 4 workspaces in a row
cat > /etc/xdg/kwinrc <<'EOF'
[org.kde.kdecoration2]
ButtonsOnLeft=M
ButtonsOnRight=IAX
BorderSize=Large
BorderSizeAuto=false

[Desktops]
Number=4
Rows=1
EOF

# Konsole: the Avola profile (used by the terminal table) in KDE's Breeze colours
install -d /usr/share/konsole
rm -f /usr/share/konsole/Gladsheim.profile   # name before the Avola rename
cat > /usr/share/konsole/Avola.profile <<EOF
[Appearance]
ColorScheme=Breeze

[General]
Name=Avola
Parent=FALLBACK/
EOF
printf '[Desktop Entry]\nDefaultProfile=Avola.profile\n' > /etc/xdg/konsolerc

# Markus 2026-12-23 (Avola settings → Pointer and window borders; avola-sizes' "default" = these):
# window borders Large (above: easier to grab), pointer 32 px (4K 27"/32"), wider grab zone around
# dividers in KDE apps (Breeze default 12)
printf '[Mouse]\ncursorSize=32\n' > /etc/xdg/kcminputrc
printf '[Style]\nSplitterProxyEnabled=true\nSplitterProxyWidth=20\n' > /etc/xdg/breezerc
# Scroll bars in GTK apps always visible (KDE's GTK settings write the user's settings.ini without this key)
for v in gtk-3.0 gtk-4.0; do
    f=/etc/${v}/settings.ini
    install -d "/etc/${v}"
    [[ -f ${f} ]] || printf '[Settings]\n' > "${f}"
    grep -q '^\[Settings\]' "${f}" || printf '\n[Settings]\n' >> "${f}"
    if grep -q '^gtk-overlay-scrolling=' "${f}"; then
        sed -i 's/^gtk-overlay-scrolling=.*/gtk-overlay-scrolling=false/' "${f}"
    else
        sed -i '/^\[Settings\]/a gtk-overlay-scrolling=false' "${f}"
    fi
    grep -qx 'gtk-overlay-scrolling=false' "${f}"
done

# Checks from the shell handover (2026-12-23 afternoon): avola-sizes knows the image's defaults,
# a command speaks German in a German session, the colour-maker is the themes pin's (Supernova Black)
test -x /usr/bin/avola-sizes
chk_home=$(mktemp -d)
sizes=$(HOME=${chk_home} XDG_CONFIG_HOME=${chk_home}/.config avola-sizes status 2>&1) || true
echo "avola-sizes status: ${sizes}"
grep -q '"pointerDefault": *32' <<<"${sizes}" && grep -q '"borderDefault": *"Large"' <<<"${sizes}" ||
    echo "::warning::avola-sizes status doesn't show 32 / Large as the defaults – check in the VM"
de=$(HOME=${chk_home} LANG=de_DE.UTF-8 LANGUAGE=de avola-sizes pointer 99 2>&1) || true
echo "German: ${de}"
grep -q 'Zeigergröße' <<<"${de}" || { echo "::error::avola-sizes doesn't speak German (translations / locale)"; exit 1; }
printf '{"theme": "supernova", "surface": "black", "mode": "dark"}' > "${chk_home}/job.json"
cm=$(python3 -I /usr/share/avola/colour-maker/colour_maker.py --input "${chk_home}/job.json" --out "${chk_home}/out" | tail -1)
python3 -I -c 'import json,sys; r=json.loads(sys.argv[1])["roles"]; assert (r["window"], r["bar"]) == ("#09090A", "#111113"), r' "${cm}"
rm -rf "${chk_home}"

# KDE's Welcome Center: not at the login any more, Avola's icon and text when opened by hand
# Avola's window frame (Containerfile stage "windowframe"): only when it was built for this image's Plasma and every
# library and symbol it needs is here. Missing = KDE's Breeze, as before; avola-look and avola-first-look see that.
WF=usr/lib64/qt6/plugins/org.kde.kdecoration3/org.avola.breeze.so
plasma=$(rpm -q --qf '%{VERSION}' plasma-breeze)
if [[ ! -s /windowframe/version || ! -s /windowframe/${WF} ]]; then
    echo "::warning::window frame: NOT in the image (not built) – KDE's Breeze title bar stays"
elif [[ $(cut -d. -f1,2 /windowframe/version) != "$(cut -d. -f1,2 <<< "${plasma}")" ]]; then
    echo "::warning::window frame: NOT in the image (built for Plasma $(cat /windowframe/version), here ${plasma})"
elif ldd -r "/windowframe/${WF}" > /tmp/wf-ldd.txt 2>&1; grep -E 'not found|undefined symbol' /tmp/wf-ldd.txt; then
    echo "::warning::window frame: NOT in the image (libraries or symbols missing, see above)"
else
    install -Dm755 "/windowframe/${WF}" "/${WF}"
    echo "window frame: org.avola.breeze is in the image (Plasma $(cat /windowframe/version), image ${plasma})"
fi
rm -f /tmp/wf-ldd.txt
rpm -ql plasma-breeze > /tmp/wf-breeze.txt; grep -E "kdecoration.*breeze.*[.]so$" /tmp/wf-breeze.txt || echo "::warning::KDE's own Breeze window frame (KWin's fallback) not found in plasma-breeze"
rm -f /tmp/wf-breeze.txt
bash "${CTX}/build_files/kde-welcome.sh"

# "Welcome to Avola" (Markus 2026-12-24): a tour of what Avola adds – our own pages and pictures from the
# shell repo (share/welcome/, docs/welcome-tour.md there), shown by KDE's Welcome Center (--pages)
if rpm -q plasma-welcome >/dev/null 2>&1; then
    v=$(rpm -q --qf '%{VERSION}' plasma-welcome)
    echo "plasma-welcome ${v}"
    [[ $(printf '%s\n' 6.4 "${v}" | sort -V | head -n1) == 6.4 ]] || { echo "::error::the tour needs Plasma 6.4 or later"; exit 1; }
    S=/tmp/kde-shell/share/welcome
    P=/usr/share/plasma/plasma-welcome/extra-pages
    I=/usr/share/avola/welcome/images
    install -d "${P}" "${I}"
    install -m644 "${S}"/pages/*.qml "${P}/"
    install -m644 "${S}"/images/*.svg "${I}/"
    install -m644 "${S}/org.avola.welcome.desktop" /usr/share/applications/org.avola.welcome.desktop
    desktop-file-validate /usr/share/applications/org.avola.welcome.desktop
    tour=$(sed -n 's/^Exec=plasma-welcome --pages //p' /usr/share/applications/org.avola.welcome.desktop)
    [[ -n ${tour} ]]
    for page in ${tour//,/ }; do
        test -f "${P}/${page}.qml"
        pic=$(sed -n 's|.*/usr/share/avola/welcome/images/\([a-z]*\)-".*|\1|p' "${P}/${page}.qml" | head -n1)
        [[ -n ${pic} ]]
        test -f "${I}/${pic}-dark.svg"
        test -f "${I}/${pic}-light.svg"
    done
    # One welcome in the app menu, not two
    W=/usr/share/applications/org.kde.plasma-welcome.desktop
    grep -q '^NoDisplay=' "${W}" || sed -i '0,/^\[Desktop Entry\]$/s//[Desktop Entry]\nNoDisplay=true/' "${W}"
    sed -i 's/^NoDisplay=.*/NoDisplay=true/' "${W}"
    grep -qx 'NoDisplay=true' "${W}"
    # Open it for real, without a screen: KDE's app names every page it can't load
    bash "${CTX}/build_files/tour-check.sh"
else
    echo "::warning::no plasma-welcome in the image – no Welcome to Avola tour"
fi

# Speakers awake (Bluetooth speakers stay on while Caffeine is on): off by default, strength 2
c=$(HOME=/tmp XDG_CONFIG_HOME=/tmp/caf avola-speakers-awake status 2>/dev/null) || true
[[ ${c} == '{"on": false, "level": 2}' ]] || { echo "::error::avola-speakers-awake status says '${c}'"; exit 1; }
# Shell handover 2026-12-25: the Caffeine timer ends after 12 hours at most; GTK apps' own window buttons
c=$(HOME=/tmp XDG_CONFIG_HOME=/tmp/caf XDG_STATE_HOME=/tmp/caf avola-caffeine status 2>/dev/null) || true
[[ ${c} == *off* ]] || { echo "::error::avola-caffeine status says '${c}', not off"; exit 1; }
if HOME=/tmp XDG_CONFIG_HOME=/tmp/caf XDG_STATE_HOME=/tmp/caf avola-caffeine on 721 >/dev/null 2>&1; then
    echo "::error::avola-caffeine takes more than 720 minutes"; exit 1
fi
rm -rf /tmp/caf
grep -rlq 'Avola: tools/title-buttons.sh' /usr/share/icons/breeze-dark ||
    echo "::warning::GTK apps keep Breeze's arrows as window buttons (title-buttons.sh found nothing)"

# What went into the image
install -d /usr/share/avola
echo "kde-shell ${KDE_SHELL_COMMIT}" > /usr/share/avola/look-versions
# PLUG's page for the tour is needed again in 48-plug.sh, after PLUG itself is in the image
install -d /tmp/plug-page/tools /tmp/plug-page/share/welcome
cp -a /tmp/kde-shell/tools/welcome-plug.sh /tmp/plug-page/tools/
cp -a /tmp/kde-shell/share/welcome/plug /tmp/plug-page/share/welcome/
rm -rf /tmp/kde-shell
