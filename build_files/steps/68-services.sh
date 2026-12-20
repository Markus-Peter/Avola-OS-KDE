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

# --- ClamAV (dx, apps/ClamAV.md): scanner + freshclam for ClamUI – nothing runs by itself ------------
if rpm -q clamav-freshclam >/dev/null 2>&1; then
    for p in clamd clamav-server clamav-data; do      # no daemon, no definitions in the image
        if rpm -q "${p}" >/dev/null 2>&1; then echo "::error::${p} must not be in the image"; exit 1; fi
    done
    rpm -ql clamav clamav-freshclam clamav-filesystem 2>/dev/null \
        | grep -E '^/usr/lib/systemd/system/[^/]+\.(service|timer|socket|path)$' > /tmp/clamav-units || true
    echo "ClamAV units:"; cat /tmp/clamav-units
    while read -r f; do
        u=${f##*/}
        if [[ -L ${f} ]]; then        # another name for a unit in the list (clamonacc → clamav-clamonacc)
            echo "  ${u}: alias of $(readlink "${f}")"; continue
        fi
        systemctl disable "${u}" 2>/dev/null || true
        state=$(systemctl is-enabled "${u}" 2>/dev/null || true)
        case ${state} in enabled|enabled-runtime|linked|linked-runtime) echo "::error::${u} is ${state}"; exit 1 ;; esac
        echo "  ${u}: ${state}"
    done < /tmp/clamav-units
    # …and nothing of them is pulled in by a target (the real proof that nothing starts by itself)
    if compgen -G '/etc/systemd/system/*.wants/*clam*' >/dev/null || compgen -G '/usr/lib/systemd/system/*.wants/*clam*' >/dev/null; then
        ls -l /etc/systemd/system/*.wants/*clam* /usr/lib/systemd/system/*.wants/*clam* 2>/dev/null
        echo "::error::a ClamAV unit is still wanted by a target"; exit 1
    fi
    rm -f /tmp/clamav-units
    command -v clamscan && command -v freshclam
    # /var/lib/clamav on machines installed before this image (image /var is used only at install)
    systemd-tmpfiles --cat-config > /tmp/tmpfiles.txt 2>/dev/null   # a file, not a pipe into grep -q (SIGPIPE)
    if ! grep -qE '^[dDvqQ][^ ]*[[:space:]]+/var/lib/clamav/?[[:space:]]' /tmp/tmpfiles.txt && [[ -d /var/lib/clamav ]]; then
        stat -c 'd /var/lib/clamav %a %U %G -' /var/lib/clamav > /usr/lib/tmpfiles.d/avola-clamav.conf
        systemd-tmpfiles --cat-config > /tmp/tmpfiles.txt 2>/dev/null
    fi
    grep -E '/var/lib/clamav' /tmp/tmpfiles.txt || { echo "::error::nothing recreates /var/lib/clamav"; exit 1; }
    rm -f /tmp/tmpfiles.txt
    # Report only (handover): what Fedora's freshclam.conf says about who may update
    echo "freshclam.conf:"; grep -E '^(Example|DatabaseOwner|DatabaseDirectory|UpdateLogFile|NotifyClamd)' /etc/freshclam.conf || true
    ls -ld /var/lib/clamav || true
fi

# --- FUSE for AppImages (report only, every spin): old AppImages need FUSE 2 (fuse-libs + fuse's
# fusermount), new ones only fusermount3 – answers the mini check for Gear Lever (next-build.md)
echo "FUSE packages:"; rpm -q fuse fuse-libs fuse3 fuse3-libs || true
ls -l /usr/bin/fusermount /usr/bin/fusermount3 2>&1 || true

# --- fstab reread after Fedora Atomic's boot-time edit (all spins, Markus 2026-12-19) ---------
# Stops util-linux's "(hint) your fstab has been modified" (e.g. during bootc upgrade).
test -f /usr/lib/systemd/system/avola-fstab-reload.service
systemctl enable avola-fstab-reload.service
[[ $(systemctl is-enabled avola-fstab-reload.service) == enabled ]]
