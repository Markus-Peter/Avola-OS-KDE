#!/usr/bin/bash
# PLUG – "Pause Lovely Uplinks Globally" (Markus 2026-12-25: in every image, off by default, no blocker).
# Built in the "linuxapps" stage (build_files/plug.sh) into a folder of its own. Everything is checked there
# BEFORE it is copied: if PLUG is missing or a check fails, the image is built without it.
# The packages it needs: apps/PLUG.md.
set -euo pipefail
P=/linuxapps/plug
leave_out() { echo "::warning::PLUG stays out of this image: $*"; rm -rf /tmp/plug-page; exit 0; }

[[ -x ${P}/usr/libexec/app-plug/plugd ]] || leave_out "it did not build (see the linuxapps stage)"
for f in bin/app-plug libexec/app-plug/window lib/systemd/system/app-plug.service \
         share/dbus-1/system.d/io.github.markuspeter.Plug1.conf \
         share/polkit-1/actions/io.github.markuspeter.Plug.policy share/app-plug/config.toml \
         share/applications/io.github.markuspeter.Plug.desktop \
         share/icons/hicolor/scalable/apps/io.github.markuspeter.Plug.svg \
         share/plasma/plasmoids/org.avola.plug/metadata.json; do
    [[ -f ${P}/usr/${f} ]] || leave_out "/usr/${f} is missing"
done
for b in plugd window; do
    libs=$(ldd "${P}/usr/libexec/app-plug/${b}") || leave_out "ldd ${b} failed"
    [[ ${libs} != *"not found"* ]] || leave_out "${b} misses libraries: $(grep 'not found' <<< "${libs}" | tr '\n' ' ')"
done
for c in nft bluetoothctl pw-dump wpctl; do command -v "${c}" >/dev/null || leave_out "${c} is not in the image"; done
/usr/bin/python3 -I -c 'from gi.repository import Gio, GLib' || leave_out "python3-gobject-base is missing"

# Password rules. Markus's exception for PLUG only (Linux-Apps CLAUDE.md, 2026-12-24): cutting an app off,
# letting a known one back in and looking need no password for the person at the screen. An app that was never
# allowed always needs the admin password. Everything from elsewhere (remote, other sessions) needs it too.
# Exactly these four actions – a new one, or a looser rule, keeps PLUG out until somebody has looked at it.
python3 -I - "${P}/usr/share/polkit-1/actions/io.github.markuspeter.Plug.policy" <<'PY' || leave_out "its password rules are not the agreed ones"
import sys, xml.etree.ElementTree as ET
got = {a.get("id").rsplit(".", 1)[1]: tuple(a.find("defaults/" + k).text for k in ("allow_any", "allow_inactive", "allow_active"))
       for a in ET.parse(sys.argv[1]).getroot().iter("action")}
want = {n: ("auth_admin", "auth_admin", "yes") for n in ("cut", "plug", "status")} | {"allow": ("auth_admin",) * 3}
print("PLUG polkit:", got)
sys.exit(got != want)
PY
/usr/bin/python3 -I -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "${P}/usr/bin/app-plug" || leave_out "its command has an error"
desktop-file-validate "${P}/usr/share/applications/io.github.markuspeter.Plug.desktop" || leave_out "its menu entry is not valid"

cp -a "${P}/usr/." /usr/
chmod 0755 /usr/bin/app-plug /usr/libexec/app-plug/plugd /usr/libexec/app-plug/window
gtk-update-icon-cache -q -f /usr/share/icons/hicolor 2>/dev/null || true

# Off until the user switches it on: not enabled, and no preset may enable it at the first boot
state=$(systemctl is-enabled app-plug.service 2>&1 || true)
[[ ${state} == disabled ]] || { echo "::error::app-plug.service is ${state}, it must be disabled"; exit 1; }
if grep -rqsE '^\s*enable\s+app-plug' /usr/lib/systemd/system-preset /etc/systemd/system-preset; then
    echo "::error::a preset would switch PLUG on"; exit 1
fi

# Its page in the "Welcome to Avola" tour, after PULSE (kept by 40-look.sh, which deletes the shell's files)
if [[ -f /usr/share/applications/org.avola.welcome.desktop ]]; then
    bash /tmp/plug-page/tools/welcome-plug.sh /
    desktop-file-validate /usr/share/applications/org.avola.welcome.desktop
    test -f /usr/share/avola/welcome/images/plug-dark.svg
    test -f /usr/share/avola/welcome/images/plug-light.svg
    bash "${CTX}/build_files/tour-check.sh"
fi
rm -rf /tmp/plug-page
echo "PLUG is in the image (${state} until the user switches it on)"
