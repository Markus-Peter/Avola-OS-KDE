---
name: Cockpit
source: rpm
id: [cockpit, cockpit-machines, cockpit-podman, cockpit-storaged, cockpit-networkmanager, cockpit-selinux, cockpit-ostree]
edition: dx
hardware: [all]
---
Web admin for the machine (VMs, Podman, storage, network, SELinux, image) – system services, so in
the image. From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal). **Off by default** (the build checks `cockpit.socket` is not enabled):
`sudo systemctl enable --now cockpit.socket`, then https://localhost:9090 – login with the account
password (PAM).
