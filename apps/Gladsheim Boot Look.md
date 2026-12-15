---
name: Gladsheim Boot Look
source: build-step
step: 65-boot.sh
edition: mini
hardware: [all]
---
GRUB menu: the Runes boot menus (std1 default; `boot-look=` and
`boot-background=granite|stones` in /etc/gladsheim/system-look.conf), 5 s; the
classic Gladsheim menu (logo, big fonts, Secure Boot fallback) if the Runes files
are missing; written to /boot at every boot by `gladsheim-grub-sync`.
Boot splash (Plymouth): Runes std2 (glowing logo, rune ring), fixed per image. Fedora logos swapped for
generic-logos (60-system.sh).
