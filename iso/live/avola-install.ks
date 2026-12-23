# Avola OS KDE installer: what Anaconda installs (included from interactive-defaults.ks;
# the VM test in iso/test includes it too). @TARGET@ is filled in by iso/build-live.sh.

# The image copy on the stick – no internet needed while installing
ostreecontainer --url=/usr/share/avola/install-image --transport=oci --no-signature-verification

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
