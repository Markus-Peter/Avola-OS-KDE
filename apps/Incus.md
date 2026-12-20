---
name: Incus
source: rpm
id: [incus, incus-agent, lxc]
edition: dx
hardware: [all]
---
System containers and VMs (Incus + LXC) – kernel features and a daemon, so in the image. From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal).
Off until used: `sudo systemctl enable --now incus.socket`, then `sudo incus admin init`. Nobody is
put into `incus-admin` (root-equivalent, same rule as Docker).
