#!/usr/bin/bash
# PTLA-portal ("Portal to Lovely Apps", Markus-Peter/Linux-Apps ptla/, Markus 2026-12-20) – the one
# place to add apps: Flatpaks (system Flathub, Flatpak's own prompt), home installs (avola-app),
# Homebrew (avola-brew), Claude Code, web apps. Opens by itself only
# at the first login (autostart entry; `ptla --first-login` exits once the welcome was seen).
# Built in the Containerfile's "linuxapps" stage (build_files/linux-apps.sh); 47-image-switcher.sh
# already copied /linuxapps/root/usr – here (after 60-system.sh put avola-app/avola-brew in place,
# after 69-homebrew.sh): its /etc part, the config, and the checks.
set -xeuo pipefail

test -x /usr/bin/ptla
chmod 0755 /usr/bin/ptla /usr/libexec/ptla/backend
chmod 0644 /usr/libexec/ptla/ways.py          # imported by the backend, never run itself (PTLA-portal v2)
# App icons in theme colours (v2): rendered through QIcon → Qt's SVG image plugin; switched with KDE's
# own plasma-changeicons, which PTLA-portal looks for in these three places
rpm -q qt6-qtsvg
# The apps' real icons (Linux-Apps 5e38611, monthly workflow; sources + licences in SOURCES.json)
icons=$(find /usr/share/ptla/icons -maxdepth 1 -name '*.png' | wc -l)
echo "PTLA-portal icons: ${icons} png + $(find /usr/share/ptla/icons -maxdepth 1 -name '*.svg' | wc -l) svg"
(( icons >= 20 )) || { echo "::error::PTLA-portal's app icons are missing"; exit 1; }
found=""
for p in /usr/libexec/plasma-changeicons /usr/lib/plasma-changeicons /usr/lib64/libexec/plasma-changeicons; do
    [[ -x ${p} ]] && { found=${p}; break; }
done
if [[ -z ${found} ]]; then
    rpm -ql plasma-workspace | grep -F plasma-changeicons || true
    echo "::error::plasma-changeicons is not where PTLA-portal looks"; exit 1
fi
echo "plasma-changeicons: ${found}"
install -Dm644 /linuxapps/root/etc/xdg/autostart/ptla-first-login.desktop /etc/xdg/autostart/ptla-first-login.desktop
grep -qx 'Exec=ptla --first-login' /etc/xdg/autostart/ptla-first-login.desktop
# Login check after an image update (Linux-Apps 0bd6240): redraws tinted icons only when colours,
# choices or the image changed
install -Dm644 /linuxapps/root/etc/xdg/autostart/ptla-retint.desktop /etc/xdg/autostart/ptla-retint.desktop
grep -qx 'Exec=ptla --retint --if-changed' /etc/xdg/autostart/ptla-retint.desktop
# PTLA's own app icon (Linux-Apps ff3012b; copied with /linuxapps/root/usr by 47-image-switcher.sh)
test -f /usr/share/icons/hicolor/scalable/apps/io.github.markuspeter.PTLA.svg
desktop-file-validate /usr/share/applications/io.github.markuspeter.PTLA.desktop /etc/xdg/autostart/ptla-first-login.desktop || true

# The edition only changes wording – whether a dx app can be ticked depends on its needs.commands
printf '{"edition": "%s"}\n' "${EDITION}" > /usr/share/ptla/config.json
python3 -I -c 'import json,sys; assert json.load(open(sys.argv[1]))["edition"] == sys.argv[2]' /usr/share/ptla/config.json "${EDITION}"

# Every library the app needs is in the image (Qt Quick, Controls, Network – no Qt headers here)
ldd /usr/bin/ptla > /tmp/ptla-ldd.txt
if grep -q 'not found' /tmp/ptla-ldd.txt; then grep 'not found' /tmp/ptla-ldd.txt; echo "::error::ptla misses libraries"; exit 1; fi
rm -f /tmp/ptla-ldd.txt

# The backend answers as a fresh user would see it: the whole catalogue (17 pages), this edition
T=$(mktemp -d)
HOME=${T} XDG_STATE_HOME=${T}/state XDG_DATA_HOME=${T}/data /usr/libexec/ptla/backend status > "${T}/status.json"
python3 -I - "${T}/status.json" "${EDITION}" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
pages = d["pages"]
apps = [a for p in pages for a in p.get("apps", [])]
assert len(pages) == 17, f"{len(pages)} pages, expected 17"
assert d["edition"] == sys.argv[2], d["edition"]
assert not [a for a in apps if a.get("name") == "Dropbox"], "Dropbox is in the image, not in PTLA-portal (Linux-Apps pin?)"
can = sum(1 for a in apps if a.get("can"))
print(f"PTLA-portal: {len(pages)} pages, {len(apps)} apps, {can} can be ticked on {sys.argv[2]}")
for a in apps:
    if not a.get("can") and a.get("whyKind") != "later":
        print(f"  greyed: {a.get('name')}: {a.get('why')}")
PY
rm -rf "${T}"

# What it calls on this image (report; the home installs and Homebrew must exist on every spin)
for c in flatpak avola-app avola-brew konsole kreadconfig6 kwriteconfig6 bootc-image-switcher plasma-discover; do
    command -v "${c}" >/dev/null || { echo "::error::PTLA-portal needs ${c}"; exit 1; }
done
systemctl is-enabled avola-flathub.timer      # Flathub itself is added at boot (avola-flathub)
echo "dx needs on ${EDITION}:"
for c in clamscan podman-compose xfreerdp distrobox protonvpn-app; do
    printf '  %-15s %s\n' "${c}" "$(command -v "${c}" || echo missing)"
done

# Shell handover 2026-12-23 afternoon: PTLA's retint with colours, catalogue in 9 languages
# (ptla has no --help; the option is a plain C string in the program – grep -c, no pipe)
n=$(grep -a -c -- '--accent' /usr/bin/ptla || true)
((n >= 1)) || { echo "::error::ptla doesn't know --retint --accent (Linux-Apps pin?)"; exit 1; }
n=$(find /usr/share/ptla/catalogue/i18n -name '*.json' | wc -l)
((n >= 9)) || { echo "::error::PTLA catalogue translations: ${n} files, 9 expected"; exit 1; }
echo "PTLA catalogue translations: ${n}"
