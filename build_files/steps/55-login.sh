#!/usr/bin/bash
# Login screen: SDDM (Wayland) with KDE's own Breeze login theme – clean KDE
# while the Avola applets are finished (Markus, 2026-12-15: the Runes theme,
# the colour palettes and the logo are out of the image for now; they stay on
# GitHub). SDDM instead of Fedora's Plasma Login Manager (Markus's choice,
# 2026-12-08). A theme that doesn't load FAILS the build.
# Lock screen and user picture: KDE's own defaults.
set -euxo pipefail

# shellcheck source=../versions.env
source "${CTX}/build_files/versions.env"
die() { echo "::error::login screen: $*"; exit 1; }

# --- SDDM on Wayland, with KWin as the greeter's compositor --------------------
dnf5 -y install --setopt=install_weak_deps=False \
    --exclude=kernel --exclude=kernel-core --exclude='kernel-modules*' \
    sddm qt6-qtsvg qt6-qtvirtualkeyboard qt6-qtmultimedia qt6-qtdeclarative \
    ImageMagick jetbrains-mono-fonts python3
dnf5 -y install --setopt=install_weak_deps=False sddm-wayland-plasma \
    || echo "sddm-wayland-plasma not available – writing the Wayland setting ourselves"
if ! grep -rqs '^DisplayServer=wayland' /usr/lib/sddm/sddm.conf.d /etc/sddm.conf.d; then
    install -d /etc/sddm.conf.d
    cat > /etc/sddm.conf.d/10-avola-wayland.conf <<'EOF'
# The greeter runs on KWin (Wayland) – Kinoite has no X server.
[General]
DisplayServer=wayland
GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell

[Wayland]
CompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1
EOF
fi
grep -rqs '^DisplayServer=wayland' /usr/lib/sddm/sddm.conf.d /etc/sddm.conf.d
command -v kwin_wayland

# --- Theme: the Avola OS login (themes repo dist/avola/sddm, placed by 40-look.sh) --------
# KDE's Breeze login stays installed (SDDM's fallback, and load-tested below too).
if [[ ! -f /usr/share/sddm/themes/breeze/Main.qml ]]; then
    dnf5 -y install --setopt=install_weak_deps=False sddm-breeze
fi
test -f /usr/share/sddm/themes/breeze/Main.qml
THEME=/usr/share/sddm/themes/avola
test -f "${THEME}/Main.qml"
grep -qx 'Theme-Id=avola' "${THEME}/metadata.desktop"
# The login uses the font family "Adwaita Sans" (Fedora's UI font)
dnf5 -y install --setopt=install_weak_deps=False adwaita-sans-fonts
fc-list : family > /tmp/font-families.txt   # no early-exit pipe (pipefail would fail on SIGPIPE)
grep -q 'Adwaita Sans' /tmp/font-families.txt
rm -f /tmp/font-families.txt
LOGIN_THEME=avola
# Lock screen: KDE's own (Plasma 6.1+ loads no lock screen from themes; colours and accent follow
# the Plasma colours by themselves). Its wallpaper for new users is the Avola wallpaper, not KDE's
# (Markus 2026-12-19: "I don't want to see the KDE background") – KDE's own setting; the shell keeps
# it in step with the desktop wallpaper later. User picture: KDE's own.
rm -f /etc/xdg/kscreenlockerrc
test -f /usr/share/wallpapers/avola-arches/metadata.json
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image \
    --group General --key Image "file:///usr/share/wallpapers/avola-arches/"
cat /etc/xdg/kscreenlockerrc
[[ $(kreadconfig6 --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image \
    --group General --key Image) == "file:///usr/share/wallpapers/avola-arches/" ]]

# --- Load test: SDDM's greeter in test mode, without a screen ---------------------
# A theme with an error makes the greeter log "Fallback to embedded theme"; a
# theme that loads keeps running until the timeout stops it. The greeter only
# logs to stderr when stderr is a terminal – so it runs in a pseudo-terminal.
GREETER=$(command -v sddm-greeter-qt6 || true)
[[ -n ${GREETER} ]] || die "sddm-greeter-qt6 not found"
mkdir -p /tmp/sddm-test-runtime
chmod 700 /tmp/sddm-test-runtime
load_test() { # <theme dir>
    local dir=$1 rc
    set +e
    XDG_RUNTIME_DIR=/tmp/sddm-test-runtime QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software USER=root \
        python3 -c 'import os, pty, sys; sys.exit(os.waitstatus_to_exitcode(pty.spawn(sys.argv[1:])))' \
        timeout -k 5 20 "${GREETER}" --test-mode --theme "${dir}" > /tmp/sddm-test.log 2>&1 < /dev/null
    rc=$?
    set -e
    echo "--- sddm-greeter test mode, ${dir} (exit ${rc}; 124 = still running after 20 s) ---"
    cat /tmp/sddm-test.log
    echo "--- end of greeter output ---"
    if grep -q 'Fallback to embedded theme' /tmp/sddm-test.log; then
        die "${dir} failed to load in SDDM's test mode (errors above)"
    fi
    grep -q "Loading file://${dir}/Main.qml" /tmp/sddm-test.log \
        || die "the greeter's log wasn't captured, so the test can't tell whether ${dir} loads"
    ((rc == 124)) || die "SDDM's greeter stopped on its own in test mode with ${dir} (exit ${rc})"
    echo "Login theme ${dir} loaded in SDDM's test mode without errors"
}
load_test /usr/share/sddm/themes/breeze
load_test "${THEME}"

# --- Activate ----------------------------------------------------------------------
install -d /etc/sddm.conf.d
cat > /etc/sddm.conf.d/20-avola-theme.conf <<EOF
[Theme]
Current=${LOGIN_THEME}
EOF
if grep -qE '^\s*Current=' /etc/sddm.conf 2>/dev/null; then
    sed -i -E "s/^\s*Current=.*/Current=${LOGIN_THEME}/" /etc/sddm.conf
fi
# Plasma (Wayland) preselected at the first login; SDDM remembers the choice after
SESSION=/usr/share/wayland-sessions/plasma.desktop
test -f "${SESSION}"
install -d /usr/share/avola
printf '[Last]\nSession=%s\n' "${SESSION}" > /usr/share/avola/sddm-state.conf
echo 'C /var/lib/sddm/state.conf 0600 sddm sddm - /usr/share/avola/sddm-state.conf' \
    > /usr/lib/tmpfiles.d/avola-sddm.conf
# --- No plasma-setup on installed systems --------------------------------------------
# Fedora 45 enables KDE's first-run assistant (plasma-setup.service): it makes
# SDDM log in as the user "plasma-setup" to create the first user. On systems
# that already have users it only fails ("Autologin failed!" at every boot –
# VM log and boot test, 2026-12-11). Off here; the ISO build will switch it on
# again for the first boot (first user on first boot, docs/lessons-learned §7).
if systemctl list-unit-files plasma-setup.service --no-legend 2>/dev/null | grep -q plasma-setup; then
    systemctl disable plasma-setup.service
    state=$(systemctl is-enabled plasma-setup.service 2>&1 || true)
    [[ ${state} != enabled ]] || die "plasma-setup.service is still enabled"
    echo "plasma-setup.service: ${state}"
fi
if grep -rqs -E '^\s*User=plasma-setup' /etc/sddm.conf /etc/sddm.conf.d /usr/lib/sddm/sddm.conf.d; then
    die "an SDDM config still logs in as plasma-setup"
fi

rm -rf /tmp/sddm-test-runtime /tmp/sddm-test.log
echo "Login theme '${LOGIN_THEME}' activated"

# --- Login screens from downloaded themes (avola-theme-system, admin password) --------
# They live in /var/lib/avola/sddm-themes (SDDM ThemeDir). SELinux: label that folder like
# SDDM's own theme folder, so the greeter may read it (the helper runs restorecon after copying).
command -v semanage >/dev/null || dnf5 -y install --setopt=install_weak_deps=False policycoreutils-python-utils
semanage fcontext -a -e /usr/share/sddm/themes /var/lib/avola/sddm-themes
want=$(matchpathcon -n /usr/share/sddm/themes/x | cut -d: -f3)
got=$(matchpathcon -n /var/lib/avola/sddm-themes/x | cut -d: -f3)
echo "SELinux type: sddm themes ${want}, downloaded login themes ${got}"
[[ ${got} == "${want}" ]] || { echo "::error::downloaded login themes would get ${got}, not ${want}"; exit 1; }
# The user's look on the Avola login (avola-login-sync): /var/lib/avola/login – the same label
semanage fcontext -a -e /usr/share/sddm/themes /var/lib/avola/login
got=$(matchpathcon -n /var/lib/avola/login/theme.conf.user | cut -d: -f3)
[[ ${got} == "${want}" ]] || { echo "::error::the login look folder would get ${got}, not ${want}"; exit 1; }

