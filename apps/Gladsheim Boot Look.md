---
name: Gladsheim Boot Look
source: build-step
step: 65-boot.sh
edition: mini
hardware: [all]
---
GRUB menu: big fonts, a placeholder "X" where the logo goes, dark colours, 5 s;
Secure Boot fallback; written to /boot at every boot by `gladsheim-grub-sync`
(it can also show theme boot menus, `boot-look=` in /etc/gladsheim/system-look.conf).
Boot splash (Plymouth): the "X" with Fedora's spinner. Clean KDE for now (2026-12-15). Fedora logos swapped for
generic-logos (60-system.sh).
