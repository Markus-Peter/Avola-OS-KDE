---
name: Windows Apps Support
source: rpm
id: [freerdp]
edition: dx
hardware: [all]
---
FreeRDP 3 (Fedora's `freerdp`) for **WinBoat**, which shows the Windows apps of its Windows container
through the host's `xfreerdp`. Every dx image gets everything WinBoat and WinPodX need (Markus,
2026-12-20, project doc `claude/welcome-helper-windows-apps-handover.md`); the rest is already in dx:
Podman (base), podman-compose (Development Tools), Docker CE (own note), qemu-kvm + libvirt (Virtual Machines).
WinBoat and WinPodX themselves are AppImages that PTLA offers (Gear Lever manages them) – not in the
image. Windows is never shipped: they download it from Microsoft during their setup; the user needs a
licence. On mini PTLA hides them (only Bottles, a Flatpak). WinBoat can run in Podman mode or, since
Docker CE is in dx (2026-12-20), in Docker mode (rootless Docker or `sudo` – nobody is in the
`docker` group).
