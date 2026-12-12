---
name: Virtual Machines
source: rpm
id: [virt-manager, libvirt, qemu-kvm, edk2-ovmf, swtpm, virt-viewer, virt-install, virtiofsd, guestfs-tools]
edition: dx
hardware: [all]
---
virt-manager with libvirt/QEMU, UEFI firmware (edk2-ovmf) and a software
TPM (swtpm) for Windows 11 guests, shared folders (virtiofsd), guestfs-tools.
`68-services.sh` turns on libvirt's sockets and `gladsheim-groups.service`
adds wheel users to the `libvirt` group at boot.
