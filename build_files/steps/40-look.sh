#!/usr/bin/bash
# The Gladsheim look: themes (Markus-Peter/themes) and the KDE shell
# (Markus-Peter/Gladsheim-KDE-shell), each at the commit pinned in
# versions.env, plus the defaults every new user starts with.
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
fetch "${THEMES_REPO}" "${THEMES_COMMIT}" /tmp/themes
fetch "${KDE_SHELL_REPO}" "${KDE_SHELL_COMMIT}" /tmp/kde-shell

# --- Themes ---------------------------------------------------------------------
DIST=/tmp/themes/dist
mkdir -p /usr/share/gladsheim/themes /usr/share/color-schemes /usr/share/konsole
cp -a "${DIST}/." /usr/share/gladsheim/themes/
install -m644 "${DIST}"/kde/*.colors /usr/share/color-schemes/
install -m644 "${DIST}"/konsole/*.colorscheme /usr/share/konsole/

# The Yggdrasil logo (boot menu, boot splash, os-release LOGO icon)
install -Dm644 /tmp/themes/branding/gladsheim-logo-yggdrasil.svg \
    /usr/share/gladsheim/branding/gladsheim-logo-yggdrasil.svg
install -Dm644 /tmp/themes/branding/gladsheim-logo-yggdrasil.svg \
    /usr/share/icons/hicolor/scalable/apps/gladsheim-logo.svg

# --- The Runes theme parts (built in the Containerfile's runes stage) -------------
# Every part in three levels (std1 / std2 / runes); pack.json is the map the
# KDE shell (gladsheim-theme) reads to apply them. Login (SDDM, 55-login.sh) and
# boot splash (Plymouth, 65-boot.sh) are installed by their own steps; the boot
# menu themes go to /usr/share/gladsheim/grub/runes for gladsheim-grub-sync.
R=/runes/parts
test -f /runes/pack.json
install -Dm644 /runes/pack.json /usr/share/gladsheim/packs/runes/pack.json
put() { # <from dir> <to dir>: copy every theme folder, readable for all
    local d
    install -d "$2"
    for d in "$1"/*/; do
        rm -rf "$2/$(basename "${d}")"
        cp -r "${d%/}" "$2/"
    done
    chmod -R u=rwX,go=rX "$2"
}
install -m644 "${R}"/colours/*.colors /usr/share/color-schemes/
put "${R}/plasma"  /usr/share/plasma/desktoptheme
put "${R}/aurorae" /usr/share/aurorae/themes
put "${R}/kvantum" /usr/share/Kvantum
put "${R}/cursors" /usr/share/icons
put "${R}/sounds"  /usr/share/sounds
put "${R}/lock"    /usr/share/plasma/look-and-feel
put "${R}/splash"  /usr/share/plasma/look-and-feel
put "${R}/grub"    /usr/share/gladsheim/grub/runes
install -d /usr/share/gladsheim/runes
cp -r "${R}/sddm" "${R}/plymouth" /usr/share/gladsheim/runes/
# Kvantum (the app-controls part) – the engine switches it on per level
dnf5 -y install --setopt=install_weak_deps=False kvantum
command -v kvantummanager
find /usr/lib64/qt6/plugins/styles -name '*kvantum*' > /tmp/kv.txt
if [[ ! -s /tmp/kv.txt ]]; then   # some Fedora releases split the Qt 6 plugin out
    dnf5 -y install --setopt=install_weak_deps=False kvantum-qt6 || true
    find /usr/lib64/qt6/plugins/styles -name '*kvantum*' > /tmp/kv.txt
fi
cat /tmp/kv.txt
if [[ ! -s /tmp/kv.txt ]]; then
    echo "::error::Kvantum has no Qt 6 style plugin – KDE apps could not use the Runes app controls"; exit 1
fi
rm -f /tmp/kv.txt
# Spot checks, one per part
for f in /usr/share/color-schemes/GladsheimDarkThemeText.colors \
         /usr/share/plasma/desktoptheme/runes-smooth/metadata.json \
         /usr/share/plasma/desktoptheme/runes-dark/metadata.json \
         /usr/share/aurorae/themes/runes-stone-gladsheim-dark/decoration.svg \
         /usr/share/Kvantum/runes-smooth-gladsheim-dark/runes-smooth-gladsheim-dark.kvconfig \
         /usr/share/icons/runes-cursor-glow-gladsheim-dark/index.theme \
         /usr/share/sounds/runes-horn/index.theme /usr/share/sounds/runes-glass/index.theme \
         /usr/share/plasma/look-and-feel/runes-lock-std1/metadata.json \
         /usr/share/plasma/look-and-feel/runes-afterlogin-std2/contents/splash/Splash.qml \
         /usr/share/gladsheim/grub/runes/runes-grub-std1/theme.txt \
         /usr/share/gladsheim/runes/sddm/runes-login-std1/Main.qml \
         /usr/share/gladsheim/runes/plymouth/runes-splash-std2/runes-splash-std2.script; do
    test -e "${f}"
done
du -sh /usr/share/Kvantum /usr/share/aurorae/themes /usr/share/gladsheim/grub/runes /usr/share/gladsheim/runes || true

DEFAULT_ID=$(sed -n '2p' "${DIST}/index.tsv" | cut -f3)
echo "Default theme: ${DEFAULT_ID}"
test -f "/usr/share/color-schemes/${DEFAULT_ID}.colors"

# --- KDE shell --------------------------------------------------------------------
bash /tmp/kde-shell/install.sh /
for f in /usr/bin/gladsheim-theme /usr/bin/gladsheim-layout /usr/bin/gladsheim-buttons \
         /usr/libexec/gladsheim-theme-apps /usr/lib/systemd/user/gladsheim-theme-apps.path \
         /usr/libexec/gladsheim-clip-to-jdownloader \
         /usr/lib/systemd/user/plasma-workspace.target.wants/gladsheim-clip-to-jdownloader.service \
         /usr/bin/gladsheim-caffeine /usr/bin/gladsheim-remind /usr/bin/gladsheim-tiling \
         /usr/bin/gladsheim-power /usr/share/plasma/plasmoids/org.gladsheim.center/contents/ui/PowerBlock.qml \
         /usr/libexec/gladsheim-first-look /usr/share/gladsheim/layouts/top.js \
         /usr/share/gladsheim/layouts/bottom.js /etc/xdg/autostart/gladsheim-first-look.desktop \
         /usr/share/plasma/plasmoids/org.gladsheim.center/metadata.json \
         /usr/bin/gladsheim-look /usr/share/plasma/wallpapers/org.gladsheim.desktop/metadata.json \
         /usr/libexec/gladsheim-claude-tab /usr/share/applications/gladsheim-claude-cli.desktop \
         /usr/share/plasma/plasmoids/org.gladsheim.settings/contents/ui/Panel.qml \
         /usr/bin/gladsheim-wallpaper /usr/libexec/gladsheim-system-look \
         /usr/share/plasma/plasmoids/org.gladsheim.meters/contents/ui/Panel.qml \
         /usr/share/gladsheim/branding/gladsheim-logo-yggdrasil.svg; do
    test -e "${f}"
done
# The old Gladsheim splash is gone (replaced by the Runes one)
test ! -e /usr/share/plasma/look-and-feel/org.gladsheim.splash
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
# Start-up splash after login: the Runes one (std2) instead of KDE's Breeze splash
grep -qx 'Theme=runes-afterlogin-std2' /etc/xdg/ksplashrc
kpackagetool6 --type Plasma/LookAndFeel --list --global > /tmp/lnf.txt 2>&1 || true
cat /tmp/lnf.txt
grep -q 'runes-afterlogin-std2' /tmp/lnf.txt
grep -q 'runes-lock-std1' /tmp/lnf.txt
rm -f /tmp/lnf.txt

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

# --- Firefox: allow the theme's colour file, Firefox's own start page -------------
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
# Colours: the default scheme's colours in the system kdeglobals, so even the
# very first login (before gladsheim-first-look runs) is in Gladsheim blue
{
    grep -v -E '^(Name|ColorScheme)=' "/usr/share/color-schemes/${DEFAULT_ID}.colors" \
        | sed "s/^\[General\]$/[General]\nColorScheme=${DEFAULT_ID}/"
} > /etc/xdg/kdeglobals
grep -q "^ColorScheme=${DEFAULT_ID}$" /etc/xdg/kdeglobals

# Window buttons right (Windows style), 4 workspaces in a row
cat > /etc/xdg/kwinrc <<'EOF'
[org.kde.kdecoration2]
ButtonsOnLeft=M
ButtonsOnRight=IAX

[Desktops]
Number=4
Rows=1
EOF

# Konsole: the Gladsheim profile with the default colours
cat > /usr/share/konsole/Gladsheim.profile <<EOF
[Appearance]
ColorScheme=${DEFAULT_ID}

[General]
Name=Gladsheim
Parent=FALLBACK/
EOF
printf '[Desktop Entry]\nDefaultProfile=Gladsheim.profile\n' > /etc/xdg/konsolerc

# What went into the image
echo "themes ${THEMES_COMMIT}" > /usr/share/gladsheim/look-versions
echo "kde-shell ${KDE_SHELL_COMMIT}" >> /usr/share/gladsheim/look-versions
rm -rf /tmp/themes /tmp/kde-shell
