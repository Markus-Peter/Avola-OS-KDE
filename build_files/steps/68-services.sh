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

# --- Docker CE (dx, apps/Docker CE.md): socket-activated; nobody in the docker group --------------
if rpm -q docker-ce >/dev/null 2>&1; then
    if rpm -q podman-docker >/dev/null 2>&1; then echo "::error::podman-docker and Docker CE both own docker"; exit 1; fi
    systemctl enable docker.socket
    [[ $(systemctl is-enabled docker.socket) == enabled ]]
    [[ $(systemctl is-enabled docker.service 2>/dev/null || true) != enabled ]] \
        || { echo "::error::docker.service must start only through its socket"; exit 1; }
    # Docker CE makes its group in %pre, which never reaches /etc/group on an image system – then
    # docker.socket fails at boot (lessons-learned). Our sysusers.d entry makes it at every boot.
    grep -qx 'g docker -' /usr/lib/sysusers.d/avola-docker.conf
    if getent group docker; then
        [[ -z $(getent group docker | cut -d: -f4) ]] || { echo "::error::the docker group must have no members"; exit 1; }
    fi
    docker --version; command -v dockerd-rootless-setuptool.sh
fi

# --- Services of the Bluefin DX additions stay off until the user switches them on ----------------
for u in cockpit.socket cockpit.service incus.socket incus.service incus-user.socket smb.service nmb.service \
         winbind.service autofs.service ydotool.service; do
    st=$(systemctl is-enabled "${u}" 2>/dev/null || true)
    case ${st} in enabled|enabled-runtime) echo "::error::${u} is ${st} – must stay off until switched on"; exit 1 ;; esac
    [[ -z ${st} ]] || echo "  ${u}: ${st}"
done
# ROCm stays out (4.8 GiB; local AI uses Vulkan – lessons-learned "ROCm"): fail if any ROCm package got in
rpm -qa --qf '%{NAME}\n' > /tmp/all-rpms.txt
if grep -E '^(rocm|hip-|hipblas|rocblas|rocsolver|rocfft|miopen|rccl)' /tmp/all-rpms.txt; then
    echo "::error::ROCm packages got into the image – Avola uses Vulkan"; exit 1
fi
rm -f /tmp/all-rpms.txt
echo "Bluefin DX additions:"; rpm -q incus cockpit bpftrace ydotool input-remapper ddcutil powertop android-tools \
    samba plasma-vault gocryptfs cryfs cascadia-code-fonts fish zsh foo2zjs 7zip-standalone virt-v2v 2>&1 || true

# --- FUSE for AppImages (report only, every spin): old AppImages need FUSE 2 (fuse-libs + fuse's
# fusermount), new ones only fusermount3 – answers the mini check for Gear Lever (next-build.md)
echo "FUSE packages:"; rpm -q fuse fuse-libs fuse3 fuse3-libs || true
ls -l /usr/bin/fusermount /usr/bin/fusermount3 2>&1 || true

# --- fstab reread after Fedora Atomic's boot-time edit (all spins, Markus 2026-12-19) ---------
# Stops util-linux's "(hint) your fstab has been modified" (e.g. during bootc upgrade).
test -f /usr/lib/systemd/system/avola-fstab-reload.service
systemctl enable avola-fstab-reload.service
[[ $(systemctl is-enabled avola-fstab-reload.service) == enabled ]]
