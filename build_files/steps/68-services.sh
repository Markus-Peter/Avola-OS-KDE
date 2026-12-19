#!/usr/bin/bash
# Services for the apps of this spin – only for what is actually installed
# (dx: Tailscale, libvirt). Also keeps their state folders under /var working
# on machines that switch to this image later: /var content of an image is
# only used at the first install, so tmpfiles.d recreates it at boot.
set -xeuo pipefail

# --- Tailscale: on, but joins nothing until `sudo tailscale up` ----------------
if rpm -q tailscale >/dev/null 2>&1; then
    systemctl enable tailscaled.service
    [[ $(systemctl is-enabled tailscaled.service) == enabled ]]
fi

# --- libvirt (virt-manager) ----------------------------------------------------
if rpm -q libvirt-daemon >/dev/null 2>&1 || rpm -q libvirt >/dev/null 2>&1; then
    for s in virtqemud virtnetworkd virtstoraged virtnodedevd virtsecretd virtinterfaced virtnwfilterd virtproxyd virtlogd virtlockd; do
        if systemctl list-unit-files "${s}.socket" --no-legend 2>/dev/null | grep -q "${s}.socket"; then
            systemctl enable "${s}.socket"
        fi
    done
    [[ $(systemctl is-enabled virtqemud.socket) == enabled ]]
    getent group libvirt
    chmod +x /usr/libexec/avola-groups
    systemctl enable avola-groups.service

    # tmpfiles.d for the folders libvirt/QEMU/swtpm put under /var
    out=/usr/lib/tmpfiles.d/avola-dx-var.conf
    : > "${out}"
    for top in /var/lib/libvirt /var/cache/libvirt /var/log/libvirt /var/lib/swtpm-localca /var/log/swtpm; do
        [[ -d ${top} ]] || continue
        find "${top}" -type d -printf 'd %p %m %u %g -\n' >> "${out}"
    done
    echo "tmpfiles for /var:"; cat "${out}"
    systemd-tmpfiles --dry-run --create "${out}" 2>&1 | tail -5 || true
else
    systemctl disable avola-groups.service 2>/dev/null || true
fi

# --- fstab reread after Fedora Atomic's boot-time edit (all spins, Markus 2026-12-19) ---------
# Stops util-linux's "(hint) your fstab has been modified" (e.g. during bootc upgrade).
test -f /usr/lib/systemd/system/avola-fstab-reload.service
systemctl enable avola-fstab-reload.service
[[ $(systemctl is-enabled avola-fstab-reload.service) == enabled ]]
