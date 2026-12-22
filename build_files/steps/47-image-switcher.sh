#!/usr/bin/bash
# Bootc Image Switcher (Markus-Peter/Linux-Apps) – opened by the boot table widget.
# Built in the Containerfile's "linuxapps" stage (build_files/linux-apps.sh); here only
# the installed files are copied and the build's config is written:
#   registry = our own (ghcr.io/<vendor>), images = every Avola OS KDE spin (spins/*.md, all
#   Fedora-based, so the same base), names = the spin notes' titles.
# Every change in the app goes through pkexec + polkit auth_admin (password every time).
set -xeuo pipefail

test -x /linuxapps/root/usr/bin/bootc-image-switcher
cp -a /linuxapps/root/usr/. /usr/
chmod 0755 /usr/bin/bootc-image-switcher /usr/libexec/bootc-image-switcher/backend \
           /usr/libexec/bootc-image-switcher/helper
chmod 0644 /usr/libexec/bootc-image-switcher/bis_common.py \
           /usr/share/polkit-1/actions/io.github.markuspeter.bootcimageswitcher.policy

CONF=/usr/share/bootc-image-switcher/config.toml
mkdir -p "$(dirname "${CONF}")"
{
    echo "# Written by Avola OS KDE's build (47-image-switcher.sh) – a local override goes to"
    echo "# /etc/bootc-image-switcher/config.toml"
    echo "registry = \"ghcr.io/${IMAGE_VENDOR,,}\""
    echo 'base     = "fedora"'
    echo 'channels = ["dev", "testing", "stable"]'
    echo 'reboot_command = ["avola-power", "reboot"]'   # SLIDE's Restart now: like the Avola menu
    echo
    echo '[images]'
    for note in /ctx/spins/*.md; do
        id=$(basename "${note}" .md)
        title=$(grep -m1 '^# ' "${note}" | sed 's/^# //; s/"/\\"/g')
        echo "\"${id}\" = \"${title:-${id}}\""
    done
    echo
    echo '# The Avola menu'"'"'s look: buttons, drop-downs, tags and cards follow its Roundness (Linux-Apps 68a916c)'
    echo '[look]'
    echo 'roundness_file    = "~/.local/state/avola/bar-buttons"'
    echo 'roundness_key     = "radius"'
    echo 'roundness_default = 100'
} > "${CONF}"
cat "${CONF}"
python3 -I -c 'import tomllib,sys; c=tomllib.load(open(sys.argv[1],"rb")); assert c["images"] and c["registry"]; assert c["reboot_command"] == ["avola-power", "reboot"]; l=c["look"]; assert l["roundness_key"]=="radius" and l["roundness_default"]==100 and l["roundness_file"].endswith("/avola/bar-buttons")' "${CONF}"

# the polkit actions must parse, and none may allow without asking
python3 -I - <<'PY'
import xml.etree.ElementTree as ET
r = ET.parse("/usr/share/polkit-1/actions/io.github.markuspeter.bootcimageswitcher.policy").getroot()
for a in r.iter("action"):
    for k in ("allow_any", "allow_inactive", "allow_active"):
        v = a.find("defaults/" + k).text
        assert v == "auth_admin", (a.get("id"), k, v)
print("polkit: every action asks for the admin password")
PY
command -v pkexec

# the timer that ends "Keep 1 week" pins
systemctl enable bootc-image-switcher-expire.timer

# Progress bar (Linux-Apps 4e7ec9a): the helper uses bootc's --progress-fd when this answers 0,
# otherwise it falls back to the plain call (bar without numbers) – report only.
if bootc upgrade --progress-fd 3 --help >/dev/null 2>&1; then   # bootc refuses fds 0–2
    echo "bootc --progress-fd: supported ($(bootc --version 2>/dev/null))"
else
    echo "bootc --progress-fd: NOT supported ($(bootc --version 2>/dev/null)) – the switcher shows a bar without numbers"
fi

# Its own app icon (Linux-Apps dd7c2d7): three stacked discs in the desktop's colours
test -f /usr/share/icons/hicolor/scalable/apps/io.github.markuspeter.BootcImageSwitcher.svg
grep -qx 'Icon=io.github.markuspeter.BootcImageSwitcher' /usr/share/applications/io.github.markuspeter.BootcImageSwitcher.desktop
