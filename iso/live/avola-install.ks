# Avola OS KDE installer: what Anaconda installs (included from interactive-defaults.ks;
# the VM test in iso/test includes it too). @TARGET@ is filled in by iso/build-live.sh.

# The image copy on the stick (container storage, iso/Containerfile.live) – no internet needed while installing
ostreecontainer --url=localhost/avola-install:latest --transport=containers-storage --no-signature-verification

# Start the graphical login. Anaconda sets multi-user.target (text login) on its own when it runs
# in text mode – the VM test does (ISO run 7: "avola login:" on tty1) – so say it explicitly.
xconfig --startxonboot

# bootupd won't install into an EFI partition that already has EFI/fedora (titanoboa's Bazzite example)
%pre-install --erroronfail --log=/tmp/avola-pre-install.log
rm -rf /mnt/sysroot/boot/efi/EFI/fedora
%end

# Afterwards the system takes its updates from its channel on ghcr.io, signature-checked
# (the same reference `avola-channel` / `bootc switch --enforce-container-sigpolicy` writes)
%post --nochroot --erroronfail --log=/tmp/avola-post-channel.log
set -eux
REF="ostree-image-signed:docker://@TARGET@"
found=0
for o in /mnt/sysroot/ostree/deploy/*/deploy/*.origin /mnt/sysimage/sysroot/ostree/deploy/*/deploy/*.origin; do
    [ -f "$o" ] || continue
    sed -i "s|^container-image-reference=.*|container-image-reference=${REF}|" "$o"
    grep -qx "container-image-reference=${REF}" "$o"
    cat "$o"
    found=1
done
[ "$found" = 1 ]
%end

# The laptop's boot entry is called "Avola OS", not "Fedora" (shim's folder stays EFI/fedora –
# that's where Fedora's signed shim expects itself). Not fatal: the system boots either way.
%post --nochroot --log=/tmp/avola-post-bootentry.log
set -x
[ -d /sys/firmware/efi ] || exit 0
efibootmgr -v
esp=$(findmnt -no SOURCE /mnt/sysroot/boot/efi)
[ -n "$esp" ] || esp=$(findmnt -no SOURCE /mnt/sysimage/boot/efi)
[ -n "$esp" ] || exit 0
disk=/dev/$(lsblk -no PKNAME "$esp" | head -1)
part=$(cat "/sys/class/block/$(basename "$esp")/partition")
for n in $(efibootmgr | sed -nE 's/^Boot([0-9A-Fa-f]{4})\*? +([Ff]edora|Avola OS)([[:space:]].*)?$/\1/p'); do
    efibootmgr -q -b "$n" -B
done
efibootmgr -q -c -d "$disk" -p "$part" -L "Avola OS" -l '\EFI\fedora\shimx64.efi'
efibootmgr -v
%end

# Keep the installer's notes on the installed system (/var/log/avola-install), for help later
%post --nochroot --log=/tmp/avola-post-logs.log
set -x
d=/mnt/sysimage/var/log/avola-install
mkdir -p "$d"
cp /tmp/avola-*.log /run/anaconda/anaconda.conf "$d"/ 2>/dev/null
cp /tmp/anaconda.log /tmp/storage.log /tmp/program.log /tmp/packaging.log "$d"/ 2>/dev/null
chmod -R go-rwx "$d"
ls -l "$d"
%end

# The same in the installed system itself: the login screen is the default target
%post --erroronfail --log=/tmp/avola-post-target.log
set -x
systemctl set-default graphical.target
systemctl get-default
systemctl is-enabled sddm.service display-manager.service || true
%end

# KDE's Welcome Center must not open over PTLA at the first login. Image 45.20261224.2 has the switch in the
# wrong file (kded6rc; KDE reads kded5rc). Newer images bring the right file themselves – then this changes nothing.
%post --log=/tmp/avola-post-welcome.log
set -x
if ! grep -qsFx '[Module-kded_plasma_welcome]' /etc/xdg/kded5rc; then
    printf '\n[Module-kded_plasma_welcome]\nautoload=false\n' >> /etc/xdg/kded5rc
    chmod 644 /etc/xdg/kded5rc
    restorecon /etc/xdg/kded5rc || true
fi
cat /etc/xdg/kded5rc
%end
