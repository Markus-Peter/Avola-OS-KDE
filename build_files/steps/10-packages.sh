#!/usr/bin/bash
# RPMs from the app notes (source: rpm) for this spin – one dnf transaction.
# Hardware packages that need a build step first (TCC needs the drivers) are
# installed by that step instead; it removes them from the list here.
set -euxo pipefail

mapfile -t PKGS < <(grep -v '^\s*$' "${LISTS}/rpm.txt" || true)

# Installed by 20-hw-tuxedo.sh after the driver build; Proton VPN in its own step below
SKIP=" tuxedo-control-center proton-vpn-gnome-desktop "
LIST=()
for p in "${PKGS[@]}"; do
    if [[ ${SKIP} != *" ${p} "* ]]; then
        LIST+=("${p}")
    fi
done

if (( ${#LIST[@]} )); then
    echo "Installing ${#LIST[@]} packages: ${LIST[*]}"
    dnf5 -y install --setopt=install_weak_deps=False "${LIST[@]}"
    rpm -q "${LIST[@]}"
else
    echo "No RPMs for this spin"
fi

# --- Proton VPN (apps/Proton VPN.md) ---------------------------------------------------
# proton-vpn-daemon's %posttrans runs `systemctl daemon-reload` and starts its split-tunneling
# service – impossible during an image build (no running systemd), and dnf counts the failed
# scriptlet as a failed transaction (build 2026-12-19). So Proton's packages are installed in a
# transaction of their own without install scripts (file triggers still run), the scripts are
# printed for the log, and the one lasting thing they do – enable the service – is done here.
if grep -qx 'proton-vpn-gnome-desktop' "${LISTS}/rpm.txt"; then
    dnf5 -y install --setopt=install_weak_deps=False --setopt=tsflags=noscripts proton-vpn-gnome-desktop
    rpm -q proton-vpn-gnome-desktop proton-vpn-gtk-app proton-vpn-daemon
    echo "--- Proton's install scripts (not run during the build):"
    rpm -q --scripts proton-vpn-daemon proton-vpn-gtk-app proton-vpn-gnome-desktop || true
    systemctl enable me.proton.vpn.split_tunneling.service
    [[ $(systemctl is-enabled me.proton.vpn.split_tunneling.service) == enabled ]]
fi
