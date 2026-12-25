#!/usr/bin/bash
# "Welcome to Avola": opens the tour in KDE's real Welcome Center, without a screen – its app names every page
# it can't load. Run by 40-look.sh, and again by 48-plug.sh with PLUG's page in it.
set -euo pipefail
tour=$(sed -n 's/^Exec=plasma-welcome --pages //p' /usr/share/applications/org.avola.welcome.desktop)
[[ -n ${tour} ]]
home=$(mktemp -d)
log=$(mktemp)
# (Kinoite has dbus-broker and no dbus-run-session – build 45.20261224.1 skipped this check for that reason)
bus=(env); if command -v dbus-run-session >/dev/null; then bus=(dbus-run-session --); fi
rc=0
HOME=${home} XDG_RUNTIME_DIR=${home} QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
    timeout 20 "${bus[@]}" plasma-welcome --pages "${tour}" > "${log}" 2>&1 || rc=$?
echo "Welcome to Avola: ${tour} (exit ${rc}; 124 = still open after 20 s, as it should be)"
sed -n 1,40p "${log}"
if grep -q "Couldn't load page" "${log}"; then echo "::error::a page of the tour doesn't load"; exit 1; fi
[[ ${rc} -eq 124 ]] || echo "::warning::the Welcome Center didn't stay open in the build – check the tour in the VM"
rm -rf "${home}" "${log}"
