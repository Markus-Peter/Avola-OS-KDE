---
name: Bootc Image Switcher
source: build-step
step: 47-image-switcher.sh
edition: mini
hardware: [all]
---
Own app (Markus-Peter/Linux-Apps, `bootc-image-switcher/`), opened by the boot table in the
bottom-left corner: shows the system images on the machine, keeps one for a week, locks one,
updates, and switches to another Gladsheim image (dev/testing/stable or a dated version) –
only our own signed images, every change asks for the admin password. Built from the commit
pinned in `build_files/versions.env` in the Containerfile's `linuxapps` stage; the image's
config lists every spin in `spins/`.
