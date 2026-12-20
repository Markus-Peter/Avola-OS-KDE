---
name: Virtual Machines
source: rpm
id: [virt-manager, libvirt, qemu-kvm, edk2-ovmf, swtpm, virt-viewer, virt-install, virtiofsd, guestfs-tools, libvirt-nss, virt-v2v, qemu-img, qemu-device-usb-redirect, qemu-char-spice, qemu-device-display-virtio-gpu, qemu-device-display-virtio-vga, usbip]
edition: dx
hardware: [all]
---
virt-manager with libvirt/QEMU, UEFI firmware (edk2-ovmf) and a software
TPM (swtpm) for Windows 11 guests, shared folders (virtiofsd), guestfs-tools.
`68-services.sh` turns on libvirt's sockets and `avola-groups.service`
adds wheel users to the `libvirt` group at boot.
**2026-12-20 (Bluefin DX comparison, Markus):** added VM names in the host (libvirt-nss), importing VMs
from other hypervisors (virt-v2v), USB redirection, SPICE, virtio GPU devices and USB over IP (usbip).
