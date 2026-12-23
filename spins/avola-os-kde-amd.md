---
image: avola-os-kde-amd
base: kinoite          # quay.io/fedora-ostree-desktops/<base>
fedora: 45             # current stable Fedora; 46 comes around April 2027 – change here
edition: mini          # mini → standard → dx (each includes the one before)
hardware: amd          # amd | nvidia | rog | tuxedo
---
# Avola OS KDE – AMD

Avola OS KDE for any computer with AMD graphics (Markus, 2026-12-23): the apps of the mini edition,
without the TUXEDO drivers and the TUXEDO Control Center. With no drivers of its own there is nothing
to sign for Secure Boot – no MOK key to enroll at install; Fedora's own signatures are enough.

Target machines: AMD laptops and desktops that aren't TUXEDOs. The small image once the TUXEDO mini
spin is dropped.

Image: `ghcr.io/markus-peter/avola-os-kde-amd:dev` (channels: dev → testing → stable).
