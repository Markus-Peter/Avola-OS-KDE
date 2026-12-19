#!/usr/bin/bash
# Boot look: the Avola OS boot menu (themes repo dist/avola/grub, fonts made here,
# written to /boot by gladsheim-grub-sync; the classic menu with a placeholder "X" stays
# as fallback) and the Avola OS boot splash (Plymouth script theme).
# Clean KDE for now (Markus 2026-12-15): the Runes boot menus and splash and the
# Yggdrasil logo are out of the image; they stay in the themes repo. Taken over
# from Valhalla-COSMIC's 65-boot.sh; lessons in docs/lessons-learned.md §6.
# Runs after 40-look.sh (logo from the themes repo) and 60-system.sh (which
# has copied system_files: GRUB theme template, gladsheim-grub-sync).
set -euxo pipefail

LOGO=/usr/share/gladsheim/branding/placeholder-x.svg
test -f "${LOGO}"

# --- GRUB: fonts big enough for a 2880x1800 laptop screen --------------------
# GRUB's own font is 16 px. grub2-mkfont turns the image's fonts into GRUB's
# format; gladsheim-grub-sync copies them to /boot at boot.
# ImageMagick stays in the image: gladsheim-grub-sync draws the logo at boot.
dnf5 -y install --setopt=install_weak_deps=False grub2-tools-extra ImageMagick file python3 \
    adwaita-sans-fonts jetbrains-mono-fonts plymouth-plugin-two-step plymouth-theme-spinner
test -f /usr/share/fonts/adwaita-sans-fonts/AdwaitaSans-Regular.ttf
test -f /usr/share/fonts/jetbrains-mono-fonts/JetBrainsMono-Regular.otf
G=/usr/share/gladsheim/grub
install -d "${G}/fonts"
grub2-mkfont -s 36 -o "${G}/fonts/menu.pf2" /usr/share/fonts/adwaita-sans-fonts/AdwaitaSans-Regular.ttf
grub2-mkfont -s 26 -o "${G}/fonts/small.pf2" /usr/share/fonts/jetbrains-mono-fonts/JetBrainsMono-Regular.otf
# Avola OS boot menu (themes repo dist/avola/grub): "Adwaita Sans Regular 30", "… Bold 30",
# "… Regular 20". grub2-mkfont names a font "<family> <style> <size>": -n sets only the family,
# the style comes from the font's Bold flag. Adwaita Sans is one variable font, so grub2-mkfont
# sees only its default (Regular) weight: the Bold is cut as a real 700 instance with fontTools
# (other axes pinned to their defaults) and flagged Bold; only if that fails, GRUB's emboldening (-b).
AS=/usr/share/fonts/adwaita-sans-fonts/AdwaitaSans-Regular.ttf
grub2-mkfont -s 30 -n "Adwaita Sans" -o "${G}/fonts/avola-regular-30.pf2" "${AS}"
grub2-mkfont -s 20 -n "Adwaita Sans" -o "${G}/fonts/avola-regular-20.pf2" "${AS}"
if dnf5 -y install --setopt=install_weak_deps=False python3-fonttools \
    && python3 - "${AS}" /tmp/AdwaitaSans-Bold.ttf <<'PY'
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
font = TTFont(sys.argv[1])
axes = {a.axisTag: a.defaultValue for a in font["fvar"].axes} if "fvar" in font else {}
if "wght" not in axes:
    sys.exit("no weight axis")
axes["wght"] = 700
bold = instancer.instantiateVariableFont(font, axes)
# Bold flags (FreeType reads fsSelection bit 5 / macStyle bit 0); not "Regular" any more
bold["OS/2"].fsSelection = (bold["OS/2"].fsSelection | 0x20) & ~0x40
bold["OS/2"].usWeightClass = 700
bold["head"].macStyle |= 1
bold.save(sys.argv[2])
print("bold instance:", axes)
PY
then
    grub2-mkfont -s 30 -n "Adwaita Sans" -o "${G}/fonts/avola-bold-30.pf2" /tmp/AdwaitaSans-Bold.ttf
    echo "Avola boot menu bold: Adwaita Sans, real weight 700"
else
    grub2-mkfont -b -s 30 -n "Adwaita Sans" -o "${G}/fonts/avola-bold-30.pf2" "${AS}"
    echo "::warning::Avola boot menu bold: emboldened Regular (fontTools instance failed)"
fi
rm -f /tmp/AdwaitaSans-Bold.ttf
dnf5 -y remove python3-fonttools >/dev/null 2>&1 || true
# The theme names the fonts: they must be exactly these
python3 - "${G}/fonts/menu.pf2" "Adwaita Sans Regular 36" "${G}/fonts/small.pf2" "JetBrains Mono Regular 26" \
    "${G}/fonts/avola-regular-30.pf2" "Adwaita Sans Regular 30" "${G}/fonts/avola-bold-30.pf2" "Adwaita Sans Bold 30" \
    "${G}/fonts/avola-regular-20.pf2" "Adwaita Sans Regular 20" <<'EOF'
import sys
args = sys.argv[1:]
for path, want in zip(args[::2], args[1::2]):
    data = open(path, "rb").read()
    i = data.find(b"NAME")
    name = data[i + 8:i + 8 + int.from_bytes(data[i + 4:i + 8], "big") - 1].decode()
    if name != want:
        sys.exit(f"::error::{path} is '{name}', theme.txt.in expects '{want}'")
    print(f"{path}: {name}")
EOF
grep -q '"Adwaita Sans Regular 36"' "${G}/theme.txt.in"
grep -q '"JetBrains Mono Regular 26"' "${G}/theme.txt.in"
# every font the Avola boot menu names must be one of these three
grep -oE '"Adwaita Sans [A-Za-z]+ [0-9]+"' /usr/share/grub/themes/avola/theme.txt | sort -u | tee /tmp/avola-fonts.txt
while read -r f; do
    [[ ${f} =~ ^\"Adwaita\ Sans\ (Regular\ 30|Bold\ 30|Regular\ 20)\"$ ]] \
        || { echo "::error::the Avola boot menu needs font ${f}, which the image doesn't make"; exit 1; }
done < /tmp/avola-fonts.txt
rm -f /tmp/avola-fonts.txt
chmod 0755 /usr/libexec/gladsheim-grub-sync
systemctl enable gladsheim-grub-sync.service

# A trial run of the renderer against a scratch /boot proves the theme renders
# (the classic Gladsheim menu – no Runes boot menus in the image for now)
T=$(mktemp -d)
mkdir -p "${T}/grub2"
# 1) the Avola OS boot menu – what every machine gets
sed -e "s#^BOOT=/boot/grub2#BOOT=${T}/grub2#" -e "s#^RUNES=.*#RUNES=${T}/no-runes#" \
    /usr/libexec/gladsheim-grub-sync > "${T}/sync"
bash "${T}/sync"
grep -q '^# Boot menu: Avola OS' "${T}/grub2/custom.cfg"
for f in custom.cfg gladsheim/theme.txt gladsheim/theme-sb.txt gladsheim/logo.jpg gladsheim/terminal_box_c.jpg \
         gladsheim/avola-regular-30.pf2 gladsheim/avola-bold-30.pf2 gladsheim/avola-regular-20.pf2; do
    test -s "${T}/grub2/${f}"
done
for f in logo terminal_box_c; do
    file "${T}/grub2/gladsheim/${f}.jpg" > "${T}/file.txt"
    grep -F 'baseline' "${T}/file.txt"
done
grep -q 'loadfont $gladsheim/avola-bold-30.pf2' "${T}/grub2/custom.cfg"
grep -q '^terminal-box: "terminal_box_\*.jpg"$' "${T}/grub2/gladsheim/theme.txt"
if grep -nE 'font *[=:]' "${T}/grub2/gladsheim/theme-sb.txt"; then
    echo "::error::the Secure Boot theme names fonts – signed GRUB only has its built-in one"; exit 1
fi
grub2-script-check "${T}/grub2/custom.cfg"
rm -rf "${T}/grub2"/*
# 2) the classic Gladsheim menu (fallback without the Avola files)
sed -i -e "s#^AVOLA=.*#AVOLA=${T}/no-avola#" "${T}/sync"
bash "${T}/sync"
for f in custom.cfg gladsheim/theme.txt gladsheim/theme-sb.txt gladsheim/logo.jpg gladsheim/select_c.jpg gladsheim/terminal_box_c.jpg gladsheim/menu.pf2 gladsheim/small.pf2; do
    test -s "${T}/grub2/${f}"
done
# Fedora's signed GRUB reads baseline JPEG only (no PNG, no progressive JPEG)
for f in logo select_c terminal_box_c; do
    file "${T}/grub2/gladsheim/${f}.jpg" > "${T}/file.txt"
    grep -F 'JPEG image data' "${T}/file.txt"
    grep -F 'baseline' "${T}/file.txt"
done
if grep -n '\.png' "${T}/grub2/gladsheim/theme.txt"; then
    echo "::error::theme.txt uses a PNG – Fedora's signed GRUB can't read it and drops the theme"; exit 1
fi
grep -q '^set timeout=5$' "${T}/grub2/custom.cfg"
if grep -n '@[A-Z]*@' "${T}/grub2/gladsheim/theme.txt"; then
    echo "::error::theme.txt has unfilled placeholders (above)"; exit 1
fi
grep -q '^terminal-box: "terminal_box_\*.jpg"$' "${T}/grub2/gladsheim/theme-sb.txt"   # no black box after Enter
grub2-script-check "${T}/grub2/custom.cfg"
# Taking over from a Valhalla system: its custom.cfg and theme folder are replaced
mkdir -p "${T}/grub2/valhalla"
echo "# Valhalla: written by valhalla-grub-sync at every boot" > "${T}/grub2/custom.cfg"
bash "${T}/sync"
grep -q '^# Gladsheim: written by gladsheim-grub-sync' "${T}/grub2/custom.cfg"
test ! -e "${T}/grub2/valhalla"
# A downloaded theme's boot menu (gladsheim-theme-system writes boot-theme= after the
# admin password): grub-sync must use it, fonts included, and write a valid custom.cfg
D=/var/lib/gladsheim/themes/buildtest/grub/buildtest-grub-x
mkdir -p "${D}"
printf 'title-text: ""\ndesktop-color: "#101216"\n+ boot_menu {\n  item_font = "Adwaita Sans Regular 36"\n}\n' > "${D}/theme.txt"
magick -size 8x8 "xc:#101216" -interlace none "JPEG:${D}/terminal_box_c.jpg"
printf 'boot-theme=%s\n' "${D}" > "${T}/look.conf"
sed -i -e "s#^CONF=.*#CONF=${T}/look.conf#" "${T}/sync"
bash "${T}/sync"
grep -q 'buildtest-grub-x (downloaded theme)' "${T}/grub2/custom.cfg"
grep -q 'item_font = "Adwaita Sans Regular 36"' "${T}/grub2/gladsheim/theme.txt"
test -s "${T}/grub2/gladsheim/menu.pf2"
grep -Eq 'background_color "#[0-9a-f]{6}"' "${T}/grub2/custom.cfg"
grub2-script-check "${T}/grub2/custom.cfg"
# a boot-theme outside /var/lib/gladsheim/themes is ignored (classic menu again)
printf 'boot-theme=/tmp/evil\n' > "${T}/look.conf"
bash "${T}/sync"
if grep -q 'downloaded theme' "${T}/grub2/custom.cfg"; then
    echo "::error::grub-sync took a boot-theme from outside /var/lib/gladsheim/themes"; exit 1
fi
rm -rf /var/lib/gladsheim/themes/buildtest
rmdir --ignore-fail-on-non-empty /var/lib/gladsheim/themes /var/lib/gladsheim 2>/dev/null || true
rm -rf "${T}"

# --- Boot splash: Avola OS (themes repo dist/avola/plymouth, placed by 40-look.sh) --------
# A Plymouth script theme: the logo with its tagline and a gold line that fills; with disk
# encryption the password field takes the line's place.
dnf5 -y install --setopt=install_weak_deps=False plymouth-plugin-script
P=/usr/share/plymouth/themes/avola
test -f "${P}/avola.plymouth"
grep -qx 'ModuleName=script' "${P}/avola.plymouth"
grep -qx "ScriptFile=${P}/avola.script" "${P}/avola.plymouth"
plymouth-set-default-theme avola
test "$(plymouth-set-default-theme)" = avola

# The splash lives in the initramfs: rebuild it (one kernel in the image),
# with the same arguments the base image used (lsinitrd shows them)
mapfile -t kernels < <(ls /usr/lib/modules)
test "${#kernels[@]}" -eq 1
KVER=${kernels[0]}
dracut --reproducible --add ostree --no-hostonly --kver "${KVER}" \
    -f "/usr/lib/modules/${KVER}/initramfs.img"
chmod 0644 "/usr/lib/modules/${KVER}/initramfs.img"
lsinitrd "/usr/lib/modules/${KVER}/initramfs.img" > /tmp/initrd-list.txt
grep -q 'usr/share/plymouth/themes/avola/avola.script' /tmp/initrd-list.txt
grep -q 'usr/share/plymouth/themes/avola/logo.png' /tmp/initrd-list.txt
grep -q 'plymouth/script.so' /tmp/initrd-list.txt
grep -q 'etc/plymouth/plymouthd.conf' /tmp/initrd-list.txt
# The TUXEDO modules must still be there after the rebuild
if [[ ${HARDWARE} == tuxedo ]]; then
    modinfo -k "${KVER}" tuxedo_keyboard >/dev/null
fi
echo "boot splash: avola in initramfs for ${KVER}"

# --- Cleanup (60-system.sh cleaned up before this step ran) -------------------
dnf5 clean all
rm -rf /var/log/dnf5* /var/lib/dnf /tmp/* || true

# --- Theme downloads: the image's key (system_files, copied by 60-system.sh) -----------
test -s /usr/share/gladsheim/keys/allowed_signers
# Theme downloads are checked with ssh-keygen -Y against the image's key (themes@gladsheim);
# the key line must parse, and a signature made with a throw-away key must be refused
command -v ssh-keygen >/dev/null || dnf5 -y install --setopt=install_weak_deps=False openssh-clients
command -v ssh-keygen
K=$(mktemp -d)
sed -n 's/^themes@gladsheim namespaces="gladsheim-theme" //p' /usr/share/gladsheim/keys/allowed_signers > "${K}/key.pub"
ssh-keygen -l -f "${K}/key.pub"
ssh-keygen -q -t ed25519 -N '' -f "${K}/other"
echo test > "${K}/file"
ssh-keygen -q -Y sign -f "${K}/other" -n gladsheim-theme "${K}/file"
if ssh-keygen -Y verify -f /usr/share/gladsheim/keys/allowed_signers -I themes@gladsheim \
        -n gladsheim-theme -s "${K}/file.sig" < "${K}/file"; then
    echo "::error::a theme signed with another key was accepted"; exit 1
fi
rm -rf "${K}"
