#!/usr/bin/bash
# Boot look: the GRUB menu (bigger fonts, Yggdrasil logo, dark colours, 5 s)
# and the boot splash (Yggdrasil logo in white, spinner under it). Taken over
# from Valhalla-COSMIC's 65-boot.sh; lessons in docs/lessons-learned.md §6.
# Runs after 40-look.sh (logo from the themes repo) and 60-system.sh (which
# has copied system_files: GRUB theme template, gladsheim-grub-sync).
set -euxo pipefail

LOGO=/usr/share/gladsheim/branding/gladsheim-logo-yggdrasil.svg
test -f "${LOGO}"

# --- GRUB: fonts big enough for a 2880x1800 laptop screen --------------------
# GRUB's own font is 16 px. grub2-mkfont turns the image's fonts into GRUB's
# format; gladsheim-grub-sync copies them to /boot at boot.
# ImageMagick stays in the image: gladsheim-grub-sync draws the logo at boot.
dnf5 -y install --setopt=install_weak_deps=False grub2-tools-extra ImageMagick file python3 \
    adwaita-sans-fonts jetbrains-mono-fonts plymouth-plugin-two-step plymouth-theme-spinner \
    plymouth-plugin-script
test -f /usr/share/fonts/adwaita-sans-fonts/AdwaitaSans-Regular.ttf
test -f /usr/share/fonts/jetbrains-mono-fonts/JetBrainsMono-Regular.otf
G=/usr/share/gladsheim/grub
install -d "${G}/fonts"
grub2-mkfont -s 36 -o "${G}/fonts/menu.pf2" /usr/share/fonts/adwaita-sans-fonts/AdwaitaSans-Regular.ttf
grub2-mkfont -s 26 -o "${G}/fonts/small.pf2" /usr/share/fonts/jetbrains-mono-fonts/JetBrainsMono-Regular.otf
# The theme names the fonts: they must be exactly these
python3 - "${G}/fonts/menu.pf2" "Adwaita Sans Regular 36" "${G}/fonts/small.pf2" "JetBrains Mono Regular 26" <<'EOF'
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
# The Runes boot menus (40-look.sh put them in ${G}/runes) use GRUB's Unifont
UNI=$(find /usr/share/grub /usr/share/grub2 -name unicode.pf2 2>/dev/null | head -n1 || true)
if [[ -z ${UNI} ]]; then
    echo "::error::no unicode.pf2 (GRUB's Unifont) in the image – the Runes boot menus need it"; exit 1
fi
install -m644 "${UNI}" "${G}/fonts/unicode.pf2"
python3 - "${G}/fonts/unicode.pf2" <<'EOF'
import sys
data = open(sys.argv[1], "rb").read()
i = data.find(b"NAME")
name = data[i + 8:i + 8 + int.from_bytes(data[i + 4:i + 8], "big") - 1].decode()
print(f"unicode.pf2: {name}")
if name != "Unifont Regular 16":
    sys.exit(f"::error::unicode.pf2 is '{name}', the Runes themes expect 'Unifont Regular 16'")
EOF
for t in std1 std2 runes; do
    test -f "${G}/runes/runes-grub-${t}/theme.txt"
    grep -q '"Unifont Regular 16"' "${G}/runes/runes-grub-${t}/theme.txt"
    grep -q '^terminal-box: "terminal_box_\*.jpg"$' "${G}/runes/runes-grub-${t}/theme.txt"   # no black box after Enter
done
grep -q '"Adwaita Sans Regular 36"' "${G}/theme.txt.in"
grep -q '"JetBrains Mono Regular 26"' "${G}/theme.txt.in"
chmod 0755 /usr/libexec/gladsheim-grub-sync
systemctl enable gladsheim-grub-sync.service

# A trial run of the renderer against a scratch /boot proves the theme renders.
# 1) The default: Runes boot menu std1 on granite
T=$(mktemp -d)
mkdir -p "${T}/grub2"
sed -e "s#^BOOT=/boot/grub2#BOOT=${T}/grub2#" -e "s#^CONF=/etc/gladsheim/system-look.conf#CONF=${T}/look.conf#" \
    /usr/libexec/gladsheim-grub-sync > "${T}/sync"
bash "${T}/sync"
grep -q '^# Runes boot menu: std1, background granite$' "${T}/grub2/custom.cfg"
for f in custom.cfg gladsheim/theme.txt gladsheim/background.jpg gladsheim/terminal_box_c.jpg gladsheim/sel_c.jpg gladsheim/unicode.pf2; do
    test -s "${T}/grub2/${f}"
done
for f in "${T}"/grub2/gladsheim/*.jpg; do
    file "${f}" > "${T}/file.txt"
    grep -F 'JPEG image data' "${T}/file.txt"
    grep -F 'baseline' "${T}/file.txt"
done
if grep -n '\.png' "${T}/grub2/gladsheim/theme.txt"; then
    echo "::error::the Runes theme.txt uses a PNG – Fedora's signed GRUB can't read it"; exit 1
fi
grep -q '^set timeout=5$' "${T}/grub2/custom.cfg"
grep -qE '^  background_color "#[0-9a-f]{6}"$' "${T}/grub2/custom.cfg"
grub2-script-check "${T}/grub2/custom.cfg"
# 2) The other background and the carved level
printf 'boot-look=runes\nboot-background=stones\n' > "${T}/look.conf"
bash "${T}/sync"
grep -q '^# Runes boot menu: runes, background stones$' "${T}/grub2/custom.cfg"
cmp "${T}/grub2/gladsheim/background.jpg" "${G}/runes/runes-grub-runes/background-stones.jpg"
cmp "${T}/grub2/gladsheim/terminal_box_c.jpg" "${G}/runes/runes-grub-runes/terminal_box_c-stones.jpg"
rm -rf "${T}"
# 3) The classic Gladsheim theme, used if the Runes files were missing
T=$(mktemp -d)
mkdir -p "${T}/grub2"
sed -e "s#^BOOT=/boot/grub2#BOOT=${T}/grub2#" -e "s#^RUNES=.*#RUNES=${T}/no-runes#" \
    /usr/libexec/gladsheim-grub-sync > "${T}/sync"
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
rm -rf "${T}"

# --- Boot splash: Yggdrasil logo in white, Fedora's spinner under it ----------
P=/usr/share/plymouth/themes/gladsheim
SPINNER=/usr/share/plymouth/themes/spinner
install -d "${P}"
cp -a "${SPINNER}"/*.png "${P}/"
sed "s/currentColor/#ffffff/g" "${LOGO}" |
    magick -background none -density 400 svg:- -resize 240x240 -depth 8 "PNG32:${P}/watermark.png"
sed -E \
    -e '/^Name\[/d' \
    -e 's/^Name=.*/Name=Gladsheim/' \
    -e 's/^Description=.*/Description=Gladsheim: Yggdrasil logo with a spinner under it/' \
    -e "s#^ImageDir=.*#ImageDir=${P}#" \
    -e 's/^VerticalAlignment=.*/VerticalAlignment=.74/' \
    -e 's/^WatermarkVerticalAlignment=.*/WatermarkVerticalAlignment=.42/' \
    "${SPINNER}/spinner.plymouth" > "${P}/gladsheim.plymouth"
grep -qx 'ModuleName=two-step' "${P}/gladsheim.plymouth"
grep -qx "ImageDir=${P}" "${P}/gladsheim.plymouth"
# The Runes boot splashes (three levels, script themes); std2 is the default.
# Switching needs all three in the initramfs plus a kernel argument – not yet
# (to check in the VM), so the splash is fixed at std2 per image for now.
for d in /usr/share/gladsheim/runes/plymouth/*/; do
    id=$(basename "${d}")
    rm -rf "/usr/share/plymouth/themes/${id}"
    cp -r "${d%/}" "/usr/share/plymouth/themes/${id}"
    chmod -R u=rwX,go=rX "/usr/share/plymouth/themes/${id}"
    test -f "/usr/share/plymouth/themes/${id}/${id}.plymouth"
done
test -f /usr/lib64/plymouth/script.so
plymouth-set-default-theme runes-splash-std2
test "$(plymouth-set-default-theme)" = runes-splash-std2

# The splash lives in the initramfs: rebuild it (one kernel in the image),
# with the same arguments the base image used (lsinitrd shows them)
mapfile -t kernels < <(ls /usr/lib/modules)
test "${#kernels[@]}" -eq 1
KVER=${kernels[0]}
dracut --reproducible --add ostree --no-hostonly --kver "${KVER}" \
    -f "/usr/lib/modules/${KVER}/initramfs.img"
chmod 0644 "/usr/lib/modules/${KVER}/initramfs.img"
lsinitrd "/usr/lib/modules/${KVER}/initramfs.img" > /tmp/initrd-list.txt
grep -q 'usr/share/plymouth/themes/runes-splash-std2/runes-splash-std2.script' /tmp/initrd-list.txt
grep -q 'usr/share/plymouth/themes/runes-splash-std2/logo.png' /tmp/initrd-list.txt
grep -q 'plymouth/script.so' /tmp/initrd-list.txt
grep -q 'etc/plymouth/plymouthd.conf' /tmp/initrd-list.txt
# The TUXEDO modules must still be there after the rebuild
if [[ ${HARDWARE} == tuxedo ]]; then
    modinfo -k "${KVER}" tuxedo_keyboard >/dev/null
fi
echo "boot splash: runes-splash-std2 in initramfs for ${KVER}"

# --- Cleanup (60-system.sh cleaned up before this step ran) -------------------
dnf5 clean all
rm -rf /var/log/dnf5* /var/lib/dnf /tmp/* || true
