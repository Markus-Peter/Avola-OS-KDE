#!/usr/bin/bash
# Third-party package repos, only where the spin needs them.
set -euxo pipefail

# /opt is a symlink to /var/opt on atomic systems; RPMs that install into /opt
# (TCC, …) need the target to exist during the build. 60-system.sh moves
# everything to /usr/lib/opt afterwards.
mkdir -p /var/opt

# --- TUXEDO (TUXEDO spins only) ---------------------------------------------
if [[ ${HARDWARE} == tuxedo ]]; then
    FEDORA_REL=$(rpm -E %fedora)
    # TUXEDO publishes one repo per Fedora release and is sometimes late with
    # a new one. Use the newest release <= ours that actually exists.
    TUX_VER=""
    for v in $(seq "${FEDORA_REL}" -1 $((FEDORA_REL - 4))); do
        if curl -fsSL -o /dev/null "https://rpm.tuxedocomputers.com/fedora/${v}/x86_64/base/repodata/repomd.xml"; then
            TUX_VER="${v}"
            break
        fi
    done
    test -n "${TUX_VER}" || { echo "No TUXEDO repo for Fedora ${FEDORA_REL} or the 4 releases before it"; exit 1; }
    echo "Using TUXEDO repo for Fedora ${TUX_VER}"
    cat > /etc/yum.repos.d/tuxedo.repo <<EOF
[tuxedo]
name=TUXEDO Computers (Fedora ${TUX_VER})
baseurl=https://rpm.tuxedocomputers.com/fedora/${TUX_VER}/x86_64/base
enabled=1
gpgcheck=1
gpgkey=https://rpm.tuxedocomputers.com/fedora/${TUX_VER}/0x54840598.pub.asc
skip_if_unavailable=False
EOF
fi

# --- Proton VPN (TUXEDO dx and ROG dx only, Markus 2026-12-20) ---------------------------
# Only for spins whose package list has it (apps/Proton VPN.md: edition dx, hardware tuxedo/rog).
# Everywhere else Proton's apps are optional home installs (claude/proton-apps-rpm-handover.md).
if grep -qx 'proton-vpn-gnome-desktop' "${LISTS}/rpm.txt"; then
    # Proton's own Fedora repository (apps/Proton VPN.md). Its key is checked against the fingerprint
    # Proton publishes for this Fedora release before anything from it is trusted; then the
    # repository's own release package (repo file + key) is checked against that key and installed.
    FEDORA_REL=$(rpm -E %fedora)
    PROTON=https://repo.protonvpn.com/fedora-${FEDORA_REL}-stable
    PROTON_FPR_45=D3AA11B3B1BFB96DF3CA26A2D59CE240EB3EE0B0     # "Proton Technologies AG (Fedora 45)"
    [[ ${FEDORA_REL} == 45 ]] || { echo "::error::Proton VPN: pin the key fingerprint for Fedora ${FEDORA_REL}"; exit 1; }
    curl -fsSL -o /tmp/protonvpn.asc "${PROTON}/public_key.asc"
    export GNUPGHOME=$(mktemp -d)     # /root doesn't exist during the build; gpg needs a home of its own
    fpr=$(gpg --show-keys --with-colons /tmp/protonvpn.asc | awk -F: '$1 == "fpr" {print $10; exit}')
    echo "Proton VPN key: ${fpr}"
    [[ ${fpr} == "${PROTON_FPR_45}" ]] || { echo "::error::Proton VPN key fingerprint is ${fpr}, expected ${PROTON_FPR_45}"; exit 1; }
    rpm --import /tmp/protonvpn.asc
    curl -fsSL -o /tmp/protonvpn-release.rpm \
        "${PROTON}/protonvpn-stable-release/protonvpn-stable-release-1.0.5-1.noarch.rpm"
    rpm -K /tmp/protonvpn-release.rpm | tee /tmp/protonvpn-release.check
    grep -qiE 'digests signatures OK|pgp.*ok' /tmp/protonvpn-release.check \
        || { echo "::error::Proton VPN release package isn't signed with the checked key"; exit 1; }
    dnf5 -y install /tmp/protonvpn-release.rpm
    ls /etc/yum.repos.d/ | grep -i proton
    rm -rf /tmp/protonvpn.asc /tmp/protonvpn-release.rpm /tmp/protonvpn-release.check "${GNUPGHOME}"
    unset GNUPGHOME
else
    echo "Proton VPN: not in this spin"
fi

# --- Docker CE (dx, apps/Docker CE.md – Markus 2026-12-20: replaces podman-docker) ----------------
# Only for spins whose package list has it. Docker's key must have the fingerprint Docker publishes
# (docs.docker.com/engine/install/fedora); the repo file is written here (not downloaded), pointing at
# the checked key. Docker has a folder for every Fedora release up to 45.
if grep -qx 'docker-ce' "${LISTS}/rpm.txt"; then
    DOCKER_FPR=060A61C51B558A7F742B77AAC52FEB6B621E9F35
    curl -fsSL --retry 3 -o /tmp/docker-ce.gpg https://download.docker.com/linux/fedora/gpg
    export GNUPGHOME=$(mktemp -d)
    gpg --batch --show-keys --with-colons /tmp/docker-ce.gpg > /tmp/docker-key.txt
    awk -F: '$1 == "fpr" || $1 == "uid" {print $1, $10}' /tmp/docker-key.txt
    grep -q "^fpr:::::::::${DOCKER_FPR}:" /tmp/docker-key.txt \
        || { echo "::error::Docker's key does not have the fingerprint ${DOCKER_FPR}"; exit 1; }
    install -Dm644 /tmp/docker-ce.gpg /etc/pki/rpm-gpg/RPM-GPG-KEY-docker-ce
    rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-docker-ce
    cat > /etc/yum.repos.d/docker-ce.repo <<'EOF'
[docker-ce-stable]
name=Docker CE Stable - $basearch
baseurl=https://download.docker.com/linux/fedora/$releasever/$basearch/stable
enabled=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-docker-ce
EOF
    rm -rf /tmp/docker-ce.gpg /tmp/docker-key.txt "${GNUPGHOME}"
    unset GNUPGHOME
else
    echo "Docker CE: not in this spin"
fi

dnf5 -y makecache
