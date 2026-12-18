---
image: avola-os-kde-tuxedo-dx
base: kinoite          # quay.io/fedora-ostree-desktops/<base>
fedora: 45             # current stable Fedora; 46 comes around April 2027 – change here
edition: dx            # mini → standard → dx (each includes the one before)
hardware: tuxedo       # amd | nvidia | rog | tuxedo
---
# Avola OS Gladsheim – TUXEDO DX

Everything of the mini spin plus the dx apps: Steam with GameMode, MangoHud
and Gamescope, virtual machines (virt-manager, libvirt, QEMU), developer
tools, Tailscale and VPN tools, HP printing. Same app policy as Starhaven's
dx. GPU memory for AI is set automatically on first boot.

Target machine: TUXEDO InfinityBook Pro AMD Gen10. Planned to replace the mini
spin once it is mature (Markus, 2026-12-12).

Image: `ghcr.io/markus-peter/avola-os-kde-tuxedo-dx:dev` (channels: dev → testing → stable).
Until 2026-12-18 named `gladsheim-tuxedo-dx` (rename to Avola OS).
