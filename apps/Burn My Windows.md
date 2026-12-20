---
name: Burn My Windows
source: build-step
step: 40-look.sh
edition: mini
hardware: [all]
---
KWin window effects for opening and closing windows (Markus, 2026-12-20, option B): TV, TV Glitch,
Glitch, Fire, Pixelate, Hexagon, Portal, Doom, Energize A/B, Incinerate, Pixel Wheel, Pixel Wipe,
RGB Warp, Team Rocket, Wisps, Aura Glow, Focus – 18 effects (its own Glide is left out; KDE has Glide).
From `Schneegans/Burn-My-Windows` at the commit pinned in `versions.env` (release v49), built in the
Containerfile's `burnmywindows` stage (`build_files/burn-my-windows.sh` – plain JavaScript + GLSL
shaders, every effect checked), installed to `/usr/share/kwin/effects/` by `40-look.sh`, licences in
`/usr/share/licenses/burn-my-windows/` (effects GPL-3.0-or-later, build script MIT). Switched from
Avola settings → Desktop → Effects (the shell's `avola-effects`, KDE's own settings); none is on by
default. Needs 3D acceleration to look right – slow in a VM without it.
