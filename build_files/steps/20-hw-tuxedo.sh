#!/usr/bin/bash
# TUXEDO drivers + Control Center (TUXEDO spins only). Taken over unchanged
# in substance from Valhalla-COSMIC (build_files/steps/30-tuxedo.sh), where it
# runs on the InfinityBook Pro AMD Gen10.
#
# The tuxedo-drivers RPM only ships DKMS *source*. DKMS normally compiles on the
# user's machine after install, which cannot work on an atomic system (/usr is
# read-only). Here we compile the modules during the image build, against the
# exact kernel that ships in this image, so they are part of the image.
set -euxo pipefail

if [[ ${HARDWARE} != tuxedo ]]; then
    echo "Not a TUXEDO spin – skipped"
    exit 0
fi
# Kernel that is in the image (not the one of the build machine!)
KVER=$(rpm -q kernel-core --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' | tail -n1)
echo "Image kernel: ${KVER}"

# Never let anything in this step touch the image's kernel: dkms "recommends"
# kernel-devel-matched, which pulls in (and upgrades to) the newest kernel from
# the repos – the kernel install then fails inside the container build.
NOKERNEL=(--setopt=install_weak_deps=False
          --exclude=kernel --exclude=kernel-core --exclude='kernel-modules*')

# Headers + kernel-devel-matched (dkms hard-requires it) for EXACTLY the image
# kernel. In the repos while that kernel is current; once Fedora has released a
# newer one, fetch the exact versions from Koji.
if ! dnf5 -y install "${NOKERNEL[@]}" "kernel-devel-${KVER}" "kernel-devel-matched-${KVER}"; then
    KV=${KVER%%-*}; KR=${KVER#*-}; KR=${KR%.x86_64}
    KOJI="https://kojipkgs.fedoraproject.org/packages/kernel/${KV}/${KR}/x86_64"
    dnf5 -y install "${NOKERNEL[@]}" \
        "${KOJI}/kernel-devel-${KVER}.rpm" \
        "${KOJI}/kernel-devel-matched-${KVER}.rpm"
fi

dnf5 -y install "${NOKERNEL[@]}" dkms

# The image kernel must still be the one we build for
test "$(rpm -q kernel-core --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' | tail -n1)" = "${KVER}"
test -d "/usr/lib/modules/${KVER}/build"

# Install the driver source WITHOUT its scriptlets – they would try to build
# for the build machine's running kernel (uname -r), which is wrong here.
dnf5 -y install "${NOKERNEL[@]}" --setopt=tsflags=noscripts tuxedo-drivers

DRV_VER=$(rpm -q tuxedo-drivers --qf '%{VERSION}')
SRC_DIR=$(ls -d /usr/src/tuxedo-drivers-* | head -n1)
DKMS_VER=${SRC_DIR##*/tuxedo-drivers-}
echo "tuxedo-drivers ${DRV_VER}, DKMS source ${SRC_DIR}"

# Secure Boot (Markus 2026-12-23): sign the drivers with Avola's own key. The private half comes in as
# a build secret (/run/secrets/MOK_KEY, never in a layer); the public half is the one users enroll
# (avola-secureboot enroll, or the ISO's install dialog). Without this, DKMS made a throwaway key per
# build (/var/lib/dkms/mok.key) that nobody could enroll – so Secure Boot refused the drivers.
MOK_KEY=/run/secrets/MOK_KEY
MOK_CERT=${CTX}/system_files/usr/share/avola/keys/avola-mok.der
test -s "${MOK_KEY}" || { echo "::error::no driver signing key (build secret MOK_KEY)"; exit 1; }
set +x
[[ $(openssl pkey -in "${MOK_KEY}" -pubout | sha256sum) == "$(openssl x509 -inform DER -in "${MOK_CERT}" -noout -pubkey | sha256sum)" ]] ||
    { echo "::error::MOK_KEY does not belong to avola-mok.der"; exit 1; }
set -x
install -d /etc/dkms
cp -a /etc/dkms/framework.conf /tmp/framework.conf.orig 2>/dev/null || true
printf 'mok_signing_key="%s"\nmok_certificate="%s"\n' "${MOK_KEY}" "${MOK_CERT}" >> /etc/dkms/framework.conf

dkms add     -m tuxedo-drivers -v "${DKMS_VER}" || true
dkms build   -m tuxedo-drivers -v "${DKMS_VER}" -k "${KVER}"
dkms install -m tuxedo-drivers -v "${DKMS_VER}" -k "${KVER}" --force

depmod -a "${KVER}"

# Back to the package's own DKMS settings (the key path only made sense during the build)
if [[ -f /tmp/framework.conf.orig ]]; then cp -a /tmp/framework.conf.orig /etc/dkms/framework.conf; else rm -f /etc/dkms/framework.conf; fi
# Every module we built must carry Avola's signature – else Secure Boot refuses it
mods=$(find "/usr/lib/modules/${KVER}/extra" -type f \( -name 'tuxedo*' -o -name 'uniwill*' -o -name 'clevo*' \))
[[ -n ${mods} ]]
for f in ${mods}; do
    signer=$(modinfo -F signer "${f}")
    [[ ${signer} == "Avola OS kernel module signing key" ]] || { echo "::error::${f##*/} is signed by '${signer:-nobody}'"; exit 1; }
done
echo "TUXEDO drivers: $(wc -w <<<"${mods}") modules signed by Avola's key"

# Sanity check: the main modules must exist for the image kernel
for m in tuxedo_keyboard tuxedo_io; do
    modinfo -k "${KVER}" "${m}" >/dev/null || { echo "Module ${m} missing for ${KVER}"; exit 1; }
done
find "/usr/lib/modules/${KVER}" -name 'tuxedo*' -o -name 'uniwill*' -o -name 'clevo*' | sort

# Own layer for the modules we compiled (no package owns them)
TUX_MODS=$(find "/usr/lib/modules/${KVER}/extra" -type f \( -name 'tuxedo*' -o -name 'uniwill*' -o -name 'clevo*' \))
bash "${CTX}/build_files/component.sh" tuxedo-drivers ${TUX_MODS}

# DKMS bookkeeping lives in /var and is useless on the installed system
rm -rf /var/lib/dkms

# TUXEDO Control Center (installs into /opt – handled in 60-system.sh)
dnf5 -y install "${NOKERNEL[@]}" tuxedo-control-center

# The headers were only needed for the module build. Remove ONLY this package:
# a normal "dnf remove" would also remove dkms and tuxedo-drivers, whose
# uninstall scriptlet deletes the modules we just built.
rpm -e --nodeps "kernel-devel-matched-${KVER}" "kernel-devel-${KVER}"

# Nothing should try to rebuild modules at boot
systemctl disable dkms.service 2>/dev/null || true

rpm -q tuxedo-control-center tuxedo-drivers

# mokutil enrolls the public key (avola-secureboot enroll); the private key must not be in the image
rpm -q mokutil >/dev/null || dnf5 -y install "${NOKERNEL[@]}" mokutil
command -v mokutil
if grep -rlsI -- '-----BEGIN PRIVATE KEY-----' /etc /usr/share/avola /var/lib 2>/dev/null; then
    echo "::error::a private key was left in the image"; exit 1
fi

# TCC's tray (Electron) crashes when it's stopped ("GPU process isn't usable", trap int3) and holds
# the logout up until systemd's 10 s SIGKILL; a login inside those 10 s fails (ksplashqml "Failed to
# create wl_display", VM 2026-12-23). The autostart entry becomes the user unit
# app-<desktop id>@autostart.service (systemd-xdg-autostart-generator), so a template drop-in
# app-tuxedo-control-center-tray@.service.d gives it 3 s.
# (TCC's package installs /etc/xdg/autostart/tuxedo-control-center-tray.desktop – if it is renamed,
# this drop-in no longer matches: say so)
[[ -f /etc/xdg/autostart/tuxedo-control-center-tray.desktop ]] ||
    echo "::warning::TCC's tray autostart entry has another name now – update the avola-stop.conf drop-in"
install -d -m 755 /usr/lib/systemd/user/app-tuxedo-control-center-tray@.service.d
cat > /usr/lib/systemd/user/app-tuxedo-control-center-tray@.service.d/avola-stop.conf <<'EOF'
# Avola OS: TCC's tray crashes on stop and would hold the logout up for 10 s; a quick login then
# fails (VM 2026-12-23). 20-hw-tuxedo.sh writes this.
[Service]
TimeoutStopSec=3
EOF
grep -qx 'TimeoutStopSec=3' /usr/lib/systemd/user/app-tuxedo-control-center-tray@.service.d/avola-stop.conf
