#!/usr/bin/bash
# Turns an Avola OS KDE image into the live system of the installer ISO (Titanoboa's
# "container-native ISO contract": live initramfs, EFI files in /boot/efi/EFI,
# /usr/lib/bootc-image-builder/iso.yaml) and sets up Anaconda to install the image copy on
# the ISO. Runs inside iso/Containerfile.live only. Lessons: docs/lessons-learned.md §7.
set -euxo pipefail

: "${IMAGE_NAME:?}" "${CHANNEL:?}"
case ${CHANNEL} in dev|testing|stable) ;; *) echo "unknown channel ${CHANNEL}"; exit 1 ;; esac
TARGET="ghcr.io/markus-peter/${IMAGE_NAME}:${CHANNEL}"
LABEL="Avola-OS-KDE"     # ISO volume label – must match root=live:CDLABEL= below
LIVE=/tmp/live
ART=/tmp/installer-art      # Avola-OS-Themes dist/avola/installer (iso.yml, THEMES_COMMIT)

# Never touch the kernel: Fedora's signed kernel boots with Secure Boot (same rule as the image build)
NOKERNEL=(--exclude=kernel --exclude=kernel-core --exclude='kernel-modules*')

mkdir -p /var/tmp /var/opt "$(realpath /root)" /etc/udev/rules.d

# --- Packages --------------------------------------------------------------------------------
# libblockdev plugins by name: blivet only recommends them, and without them Anaconda shows no disks
dnf5 -y install "${NOKERNEL[@]}" \
    dracut-live livesys-scripts anaconda-live grub2-efi-x64-cdboot qemu-guest-agent mokutil kdialog efibootmgr \
    libblockdev-btrfs libblockdev-crypto libblockdev-dm libblockdev-fs libblockdev-loop \
    libblockdev-lvm libblockdev-mdraid libblockdev-nvme libblockdev-part libblockdev-swap

# --- /mnt as a real folder ------------------------------------------------------------------
# In the image /mnt is a link to var/mnt; Anaconda's systemd-tmpfiles run against
# /mnt/sysroot then stops with exit code 73 near the end of the install (Valhalla ROG ISO,
# 2026-12-07; bluefin#5276). Only the live system changes, never the installed one.
if [[ -L /mnt ]]; then rm /mnt; fi
mkdir -p /mnt
[[ -d /mnt && ! -L /mnt ]]

# --- Live session ------------------------------------------------------------------------------
# livesys-scripts makes the user "liveuser" and logs it into Plasma through SDDM
sed -i 's/^#\?livesys_session=.*/livesys_session="kde"/' /etc/sysconfig/livesys
grep -qx 'livesys_session="kde"' /etc/sysconfig/livesys
systemctl enable livesys.service livesys-late.service
systemctl enable qemu-guest-agent.service 2>/dev/null || true   # VM install test (iso/test)

# The live user's login: livesys-scripts edits /etc/sddm.conf, and on Avola the result was a greeter
# with SDDM's built-in compositor default (weston, not installed) crashing in a loop and no
# autologin (ISO run 3, 2026-12-23). So a small unit writes /etc/sddm.conf itself after livesys
# and before SDDM starts: autologin into Avola's Plasma session, KWin as the greeter's compositor.
SESSION=$(sed -n 's/^Session=//p' /usr/share/avola/sddm-state.conf)
SESSION=$(basename "${SESSION}")
[[ -n ${SESSION} ]] && test -f "/usr/share/wayland-sessions/${SESSION}"
sed "s/@SESSION@/${SESSION}/" "${LIVE}/avola-live-sddm.conf" > /usr/share/avola/live-sddm.conf
install -Dm644 "${LIVE}/avola-live-login.service" /usr/lib/systemd/system/avola-live-login.service
systemctl enable avola-live-login.service
cat /usr/share/avola/live-sddm.conf

# udftools' rule runs pktsetup on every CD drive; on the VM's virtual drive it fails and runs
# again, so udev never settles and Anaconda waits 5 minutes at each step (ISO run 3). A USB
# stick is no CD drive – the rule does nothing useful in the live system.
for r in /usr/lib/udev/rules.d/*.rules; do
    if grep -q pktsetup "${r}"; then
        ln -sf /dev/null "/etc/udev/rules.d/$(basename "${r}")"
        echo "live system: udev rule ${r} off"
    fi
done

# Nothing in the live session updates or sets up the machine – it is thrown away at shutdown
for u in rpm-ostreed-automatic.timer bootc-fetch-apply-updates.timer avola-flathub.timer \
         avola-gpu-memory.service avola-migrate.service avola-grub-sync.service \
         rpm-ostree-countme.timer fwupd-refresh.timer bootloader-update.service; do
    systemctl disable "${u}" 2>/dev/null || true
done
for u in avola-user-setup.service avola-app-update.timer; do
    systemctl --global disable "${u}" 2>/dev/null || true
done
rm -f /etc/xdg/autostart/ptla-first-login.desktop     # PTLA's welcome belongs to the installed system

# The screen stays on and unlocked while someone waits for the installer (ISO run 7: the screen went
# dark after 5 minutes). Live system only – installed systems keep KDE's energy settings.
install -Dm644 "${LIVE}/powerdevilrc" /etc/xdg/powerdevilrc
install -Dm644 "${LIVE}/kscreenlockerrc" /etc/xdg/kscreenlockerrc

# No alert sounds: KDE plays one with every question window, which sounds as if something went wrong (Markus
# 2026-12-25). KDE's own switch, live system only – installed systems keep their sounds.
kwriteconfig6 --file /etc/xdg/kdeglobals --group Sounds --key Enable false
chmod 644 /etc/xdg/kdeglobals
[[ $(kreadconfig6 --file /etc/xdg/kdeglobals --group Sounds --key Enable) == false ]]

# KDE's Welcome Center stays off here too (also in the image, 40-look.sh; here for an older image)
bash /tmp/avola-kde-welcome.sh
# kded6 still reads its settings from kded5rc (KDE/kded src/kded.cpp); image 45.20261224.2 has them in
# kded6rc, where nobody looks (ISO run 8, 2026-12-25: the window still opened)
kwriteconfig6 --file /etc/xdg/kded5rc --group Module-kded_plasma_welcome --key autoload false
chmod 644 /etc/xdg/kded5rc
grep -A1 -Fx '[Module-kded_plasma_welcome]' /etc/xdg/kded5rc | grep -x 'autoload=false'
test -f /usr/lib64/qt6/plugins/kf6/kded/kded_plasma_welcome.so

# ostree needs a lot of room in /var/tmp while it installs; in the live system /var/tmp would
# be on the small /run tmpfs (titanoboa example, Bazzite)
rm -rf /var/tmp
mkdir -p /var/tmp
install -Dm644 "${LIVE}/var-tmp.mount" /etc/systemd/system/var-tmp.mount
systemctl enable var-tmp.mount

# Marker: this is the live system (the installed system never has it – checked by iso/test)
printf 'image=%s\nchannel=%s\n' "${IMAGE_NAME}" "${CHANNEL}" > /usr/share/avola/live

# --- Installer ---------------------------------------------------------------------------------
# Anaconda profile for ID=avola: everything from Fedora's KDE Atomic profile (btrfs, the EFI
# folder "fedora" that shim is signed for) – Anaconda finds no profile for an unknown os_id.
BASE=""
for p in fedora-kinoite fedora-kde fedora; do
    if grep -qs "^profile_id = ${p}$" /etc/anaconda/profile.d/*.conf; then BASE=${p}; break; fi
done
ls /etc/anaconda/profile.d/
[[ -n ${BASE} ]]
sed "s/@BASE@/${BASE}/" "${LIVE}/anaconda-avola.conf" > /etc/anaconda/profile.d/avola.conf
cat /etc/anaconda/profile.d/avola.conf

install -d /usr/share/avola/installer
sed -e "s|@TARGET@|${TARGET}|g" "${LIVE}/avola-install.ks" > /usr/share/avola/installer/avola-install.ks
printf '%%include /usr/share/avola/installer/avola-install.ks\n' > /usr/share/anaconda/interactive-defaults.ks
cat /usr/share/avola/installer/avola-install.ks
grep -q "ostree-image-signed:docker://${TARGET}" /usr/share/avola/installer/avola-install.ks

# "Install Avola OS" in the app menu, and opened by itself at the live login. It starts with the
# Secure Boot key window (TUXEDO images with Secure Boot on), then the installer.
install -Dm755 "${LIVE}/avola-install-start" /usr/libexec/avola-install-start
bash -n /usr/libexec/avola-install-start
command -v kdialog
DESK=/usr/share/applications/liveinst.desktop
test -f "${DESK}"
sed -i -e 's/^Name=.*/Name=Install Avola OS/' -e '/^Name\[/d' \
       -e 's/^GenericName=.*/GenericName=Installer/' -e '/^GenericName\[/d' \
       -e 's/^Comment=.*/Comment=Install Avola OS on this computer/' -e '/^Comment\[/d' \
       -e 's|^Exec=.*|Exec=/usr/libexec/avola-install-start|' -e '/^TryExec=/d' \
       -e 's/^Icon=.*/Icon=avola-installer/' "${DESK}"
install -Dm644 "${DESK}" /etc/xdg/autostart/avola-install.desktop
# At the login: the "Welcome to Avola" tour with an install page in front and at the end, instead of KDE's own welcome
command -v plasma-welcome
test -f /usr/share/applications/org.avola.welcome.desktop
install -Dm644 "${LIVE}/00-Install.qml" /usr/share/plasma/plasma-welcome/extra-pages/00-Install.qml
install -Dm644 "${LIVE}/99-Install.qml" /usr/share/plasma/plasma-welcome/extra-pages/99-Install.qml
for t in dark light; do
    install -Dm644 "/usr/share/avola/logo/avola-mark-${t}.svg" "/usr/share/avola/installer/start-${t}.svg"
done
sed -i 's|^Exec=.*|Exec=/usr/libexec/avola-install-start --welcome|' /etc/xdg/autostart/avola-install.desktop
grep -qx 'Name=Install Avola OS' /etc/xdg/autostart/avola-install.desktop
grep -qx 'Exec=/usr/libexec/avola-install-start --welcome' /etc/xdg/autostart/avola-install.desktop
grep -qx 'Exec=/usr/libexec/avola-install-start' "${DESK}"
grep -qx 'Icon=avola-installer' "${DESK}"

# --- Avola's look in the installer ---------------------------------------------------------------
# Icons: Avola's installer and Secure Boot key icons; Fedora's installer icon files get Avola's
# picture too, because the installer window asks for that name itself.
H=/usr/share/icons/hicolor
for d in "${ART}"/hicolor/*/apps; do
    size=$(basename "$(dirname "${d}")")
    install -Dm644 "${d}/avola-installer.png" "${H}/${size}/apps/avola-installer.png"
    install -Dm644 "${d}/avola-secureboot-key.png" "${H}/${size}/apps/avola-secureboot-key.png"
done
install -Dm644 "${ART}/avola-installer.svg" "${H}/scalable/apps/avola-installer.svg"
install -Dm644 "${ART}/avola-secureboot-key.svg" "${H}/scalable/apps/avola-secureboot-key.svg"
install -Dm644 "${ART}/avola-installer-symbolic.svg" "${H}/symbolic/apps/avola-installer-symbolic.svg"
while IFS= read -r f; do
    case ${f} in
        *-symbolic.svg) cp "${ART}/avola-installer-symbolic.svg" "${f}" ;;
        *.svg)          cp "${ART}/avola-installer.svg" "${f}" ;;
        *.png)          size=$(basename "$(dirname "$(dirname "${f}")")")
                        src="${ART}/hicolor/${size}/apps/avola-installer.png"
                        [[ -f ${src} ]] || src="${ART}/hicolor/256x256/apps/avola-installer.png"
                        cp "${src}" "${f}" ;;
    esac
    echo "Avola's icon now in ${f}"
done < <(find "${H}" -name 'org.fedoraproject.AnacondaInstaller*' -type f)
gtk-update-icon-cache -q -f "${H}" 2>/dev/null || true

# Installer window (Anaconda's web UI runs in cockpit): header logo, favicon and button colours come
# from cockpit's branding folder, which cockpit picks by os-release ID → /usr/share/cockpit/branding/avola
B=/usr/share/cockpit/branding/avola
test -d /usr/share/cockpit/branding
install -d "${B}"
install -m644 "${ART}/installer-logo-light.svg" "${ART}/installer-logo-dark.svg" "${B}/"
install -m644 "${ART}/installer-favicon-32.png" "${B}/favicon.ico"
install -m644 "${ART}/installer-favicon.svg" "${B}/favicon.svg"
install -m644 "${ART}/hicolor/256x256/apps/avola-installer.png" "${B}/apple-touch-icon.png"
install -m644 "${LIVE}/cockpit-branding.css" "${B}/branding.css"
ls -l "${B}"

# --- Live initramfs ----------------------------------------------------------------------------
mapfile -t KVERS < <(find /usr/lib/modules -mindepth 1 -maxdepth 1 -type d -printf '%f\n')
[[ ${#KVERS[@]} -eq 1 ]] || { echo "expected one kernel, found: ${KVERS[*]}"; exit 1; }
KVER=${KVERS[0]}
DRACUT_NO_XATTR=1 dracut --force --no-hostonly --reproducible --zstd \
    --add "dmsquash-live dmsquash-live-autooverlay" \
    --kver "${KVER}" "/usr/lib/modules/${KVER}/initramfs.img"
lsinitrd "/usr/lib/modules/${KVER}/initramfs.img" > /tmp/lsinitrd.txt
grep -q 'dmsquash-live-root' /tmp/lsinitrd.txt
ls -lh "/usr/lib/modules/${KVER}/initramfs.img"

# --- UEFI files where Titanoboa expects them (/boot/efi/EFI/<vendor>) ----------------------
# bootc images never write /boot; Fedora 45 keeps shim and GRUB under /usr/lib/efi/<package>/<version>/EFI.
rm -rf /boot/efi/EFI
mkdir -p /boot/efi
for d in /usr/lib/efi/*/*/EFI; do
    [[ -d ${d} ]] && cp -a "${d}" /boot/efi/
done
if [[ ! -f /boot/efi/EFI/fedora/gcdx64.efi || ! -f /boot/efi/EFI/fedora/shimx64.efi ]]; then
    # Older layout: unpack the packages and find the files by name (Valhalla, lessons-learned §7)
    WORK=/tmp/efi-unpack
    mkdir -p "${WORK}/rpms" "${WORK}/root"
    dnf5 -y download --destdir="${WORK}/rpms" shim-x64 grub2-efi-x64 grub2-efi-x64-cdboot
    for r in "${WORK}"/rpms/*.rpm; do (cd "${WORK}/root" && rpm2cpio "${r}" | cpio -idmu --quiet); done
    for f in shimx64.efi grubx64.efi mmx64.efi gcdx64.efi; do
        src=$(find "${WORK}/root" -type f -iname "${f}" | sort | head -n1)
        [[ -n ${src} ]] && install -Dm644 "${src}" "/boot/efi/EFI/fedora/${f}"
    done
    install -Dm644 /boot/efi/EFI/fedora/shimx64.efi /boot/efi/EFI/BOOT/BOOTX64.EFI
    rm -rf "${WORK}"
fi
# shim from the stick: BOOTX64.EFI starts grubx64.efi next to it. fbx64.efi (fallback) would
# write boot entries into the firmware from a USB stick – never on an installer medium.
install -Dm644 /boot/efi/EFI/fedora/grubx64.efi /boot/efi/EFI/BOOT/grubx64.efi
[[ -f /boot/efi/EFI/fedora/mmx64.efi ]] && install -Dm644 /boot/efi/EFI/fedora/mmx64.efi /boot/efi/EFI/BOOT/mmx64.efi
rm -f /boot/efi/EFI/BOOT/fbx64.efi
find /boot/efi/EFI -type f | sort
for f in BOOT/BOOTX64.EFI BOOT/grubx64.efi fedora/shimx64.efi fedora/grubx64.efi fedora/gcdx64.efi; do
    test -f "/boot/efi/EFI/${f}"
done

# --- Boot menu of the stick -------------------------------------------------------------------
# Avola's own boot menu (the installed system's, Markus 2026-12-24): theme files + fonts on the ISO
# in /boot/grub2/theme; the Secure Boot version uses GRUB's built-in font at 1024x768, because
# signed GRUB refuses unsigned font files (lessons-learned §6).
T=/usr/lib/bootc-image-builder/grub-theme
GF=/usr/share/avola/grub/fonts
rm -rf "${T}"
install -d "${T}"
# from the themes pin (iso.yml, THEMES_COMMIT), so a boot menu fix reaches the stick before the next image
cp -a /tmp/grub-avola/. "${T}/"
cp -a "${GF}"/avola-regular-30.pf2 "${GF}"/avola-bold-30.pf2 "${GF}"/avola-regular-20.pf2 "${T}/"
test -f "${T}/theme.txt"
test -f "${T}/theme-sb.txt"
BG=$(sed -nE 's/^desktop-color: *"#([0-9A-Fa-f]{6})".*/\1/p' "${T}/theme.txt" | tr 'A-F' 'a-f')
[[ ${BG} =~ ^[0-9a-f]{6}$ ]] || BG=0e0f13
sed "s/@BG@/${BG}/" "${LIVE}/grub-theme.cfg" > "${T}/theme.cfg"
if grep -n '\.png' "${T}/theme.txt" "${T}/theme-sb.txt"; then echo "the boot menu uses a PNG – signed GRUB can't read it"; exit 1; fi
ls -l "${T}"
mkdir -p /usr/lib/bootc-image-builder
cat > /usr/lib/bootc-image-builder/iso.yaml <<EOF
label: "${LABEL}"
grub2:
  default: 0
  timeout: 10
  entries:
    - name: "Try or install Avola OS KDE"
      linux: "/images/pxeboot/vmlinuz quiet rhgb root=live:CDLABEL=${LABEL} enforcing=0 rd.live.image"
      initrd: "/images/pxeboot/initrd.img"
    - name: "Try or install Avola OS KDE (safe graphics)"
      linux: "/images/pxeboot/vmlinuz quiet rhgb root=live:CDLABEL=${LABEL} enforcing=0 rd.live.image nomodeset"
      initrd: "/images/pxeboot/initrd.img"
EOF
cat /usr/lib/bootc-image-builder/iso.yaml

dnf5 clean all
rm -rf /var/cache/libdnf5/* /var/log/dnf5.log* 2>/dev/null || true
